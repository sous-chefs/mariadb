# frozen_string_literal: true

require 'spec_helper'

RSpec.describe 'mariadb_repository' do
  step_into :mariadb_repository
  platform 'centos-stream', '9'

  recipe { mariadb_repository 'install' }

  it 'uses the vendor RHEL repository on CentOS Stream' do
    expect(chef_run).to create_yum_repository('MariaDB 11.4').with(
      baseurl: 'https://dlm.mariadb.com/repo/mariadb-server/11.4/yum/rhel/$releasever/$basearch'
    )
  end

  context 'on Debian 13' do
    platform 'debian', '13'

    recipe do
      mariadb_repository 'install' do
        version '11.8'
      end
    end

    let(:policy) { '500 https://deb.debian.org/debian trixie/main' }

    before do
      stubs_for_resource('execute[refresh MariaDB package indexes]') do |resource|
        allow(resource).to receive_shell_out('apt-cache', 'policy', 'mariadb-client').and_return(double(stdout: policy))
      end
    end

    it 'uses the vendor ASCII key and a strict refresh' do
      key = '/etc/apt/keyrings/mariadb_org_repository.asc'
      expect(chef_run).to create_remote_file(key).with(source: ['https://mariadb.org/mariadb_release_signing_key.pgp'], mode: '0644')
      expect(chef_run).to add_apt_repository('mariadb_org_repository').with(signed_by: key, cache_rebuild: false)
      expect(chef_run).to run_execute('refresh MariaDB package indexes').with(command: 'apt-get -q --error-on=any update')
    end

    context 'when the vendor index is already present' do
      let(:policy) { '500 https://mirror.mariadb.org/repo/11.8/debian trixie/main' }

      it 'does not refresh on every converge' do
        expect(chef_run).not_to run_execute('refresh MariaDB package indexes')
      end
    end
  end
end
