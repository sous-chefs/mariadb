require 'spec_helper'

RSpec.describe 'mariadb_replication' do
  step_into :mariadb_replication
  platform 'debian', '12'

  # Chef loads the current state before and after convergence.
  let(:queries) { [] }
  let(:status) { '' }
  let(:server_version) { '10.11.0' }
  let(:threads) { "No\tNo" }
  let(:existing) do
    "Connection_name\tMaster_Host\tMaster_Port\tMaster_User\tConnect_Retry\tSlave_IO_Running\tSlave_SQL_Running\n" \
      "west\tprimary\t3306\tsync\t30\t#{threads}\n"
  end

  before do
    allow(IO).to receive(:readlines).and_call_original
    allow(IO).to receive(:readlines).with('/var/lib/mysql/master-west.info').and_return(Array.new(6, 'pass'))
    stubs_for_resource('mariadb_replication[west]') do |resource|
      allow(resource).to receive(:execute_sql) do |query, *_|
        queries << query
        status
      end
    end
    stubs_for_provider('mariadb_replication[west]') do |provider|
      allow(provider).to receive(:mariadb_version).and_return(server_version)
      allow(provider).to receive(:execute_sql) do |query, *_|
        queries << query
        ''
      end
    end
  end

  recipe do
    mariadb_replication 'west' do
      master_user 'sync'
      master_host 'primary'
      master_password 'pass'
      master_log_file 'bin.001'
      master_log_pos 4
      master_connect_retry '15'
      action :add
    end
  end

  it 'sets the binlog coordinates and retry interval for a new channel' do
    chef_run
    expect(queries.grep(/CHANGE MASTER/).first).to include("MASTER_LOG_FILE='bin.001'", 'MASTER_LOG_POS=4', 'MASTER_CONNECT_RETRY=15')
  end

  context 'with an existing stopped channel' do
    let(:status) { existing }

    it 'detects an interval change without another status lookup inside the action' do
      chef_run
      expect(queries.grep(/SHOW/)).to eq(['SHOW ALL SLAVES STATUS'] * 2)
      expect(queries.grep(/CHANGE MASTER/).first).to include('MASTER_CONNECT_RETRY=15')
      expect(queries.grep(/CHANGE MASTER/).first).not_to include('MASTER_LOG_POS')
    end

    context 'with a matching interval' do
      let(:status) { existing.sub("30\t", "15\t") }

      it 'leaves the channel unchanged' do
        chef_run
        expect(queries).to eq(['SHOW ALL SLAVES STATUS'] * 2)
      end
    end

    context 'when only the SQL thread runs' do
      let(:threads) { "No\tYes" }

      it 'reports partial replication and protects the active thread' do
        expect(Chef::Log).to receive(:warn).with(/west.*IO=No.*SQL=Yes/).at_least(:once)
        chef_run
        expect(queries).to eq(['SHOW ALL SLAVES STATUS'] * 2)
      end
    end
  end

  context 'when status cannot be read' do
    let(:status) { raise 'SQL ERROR' }

    it 'stops without changing the channel' do
      expect { chef_run }.to raise_error(/SQL ERROR/)
      expect(queries.grep(/CHANGE MASTER/)).to be_empty
    end
  end

  context 'with GTID requested before 10.0.2' do
    let(:server_version) { '10.0.1' }

    recipe do
      mariadb_replication 'west' do
        master_user 'sync'
        master_host 'primary'
        master_password 'pass'
        master_use_gtid 'Current_Pos'
        master_log_file 'bin.001'
        master_log_pos 4
      end
    end

    context 'at the GTID boundary' do
      let(:server_version) { '10.0.2' }

      it 'uses the requested GTID mode' do
        chef_run
        expect(queries.grep(/CHANGE MASTER/).first).to include('MASTER_USE_GTID=Current_Pos')
      end
    end

    it 'warns about the minimum version and uses the binlog' do
      expect(Chef::Log).to receive(:warn).with(/10.0.2 or newer/)
      chef_run
      expect(queries.grep(/CHANGE MASTER/).first).to include('MASTER_LOG_POS=4')
    end
  end
end
