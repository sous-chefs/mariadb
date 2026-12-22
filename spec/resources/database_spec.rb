require 'spec_helper'

RSpec.describe 'mariadb_database' do
  step_into :mariadb_database
  platform 'debian', '12'

  let(:calls) { [] }

  before do
    stubs_for_resource('mariadb_database[app_db]') do |resource|
      allow(resource).to receive(:shell_out) do |command, options|
        calls << [command, options]
        double(exitstatus: 0, stdout: '')
      end
    end
    stubs_for_provider('mariadb_database[app_db]') do |provider|
      allow(provider).to receive(:shell_out) do |command, options|
        calls << [command, options]
        double(exitstatus: 0, stdout: '')
      end
    end
  end

  context 'with a local socket' do
    recipe do
      mariadb_database 'app_db' do
        socket '/run/custom mysql.sock'
        sql 'SELECT 1'
        action :query
      end
    end

    it 'uses the requested socket without implicitly selecting a database' do
      chef_run
      command, options = calls.find { |cmd, _| cmd.include?('SELECT 1') }
      expect(Shellwords.split(command)).to include('/run/custom mysql.sock')
      expect(command).not_to include('app_db', '--ssl')
      expect(options).not_to have_key(:timeout)
    end
  end

  context 'with TLS and a longer timeout' do
    recipe do
      mariadb_database 'app_db' do
        host 'db.example.org'
        port 3307
        use_ssl true
        ssl_ca '/etc/db ca.pem'
        query_timeout 1200
        query_database 'reports'
        sql 'SELECT 1'
        action :query
      end
    end

    it 'configures the client and selects the requested database for the query' do
      chef_run
      command, options = calls.find { |cmd, _| cmd.include?('SELECT 1') }
      args = Shellwords.split(command)
      expect(args).to include('--ssl', '--ssl-verify-server-cert', '--ssl-ca=/etc/db ca.pem', 'db.example.org', '3307')
      expect(args.last).to eq('--database=reports')
      expect(options[:timeout]).to eq(1200)
    end
  end

  context 'when the exact schema is absent' do
    recipe do
      mariadb_database 'app_db' do
        action :drop
      end
    end

    it 'looks up a literal name instead of treating underscores as wildcards' do
      chef_run
      expect(calls.first.first).to include('information_schema.SCHEMATA', 'SCHEMA_NAME =')
      expect(calls.map(&:first).join).not_to include(' LIKE ', 'DROP DATABASE')
    end
  end
end
