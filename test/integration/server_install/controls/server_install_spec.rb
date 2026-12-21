# frozen_string_literal: true

version = file('/tmp/mariadb_version').content

if os.name == 'debian' && os.release.to_i == 13
  describe command('apt-cache policy mariadb-server') do
    its('exit_status') { should eq 0 }
    its('stdout') { should match(/^\s*Installed: (\S+\+maria\S*)\s+Candidate: \1$/) }
    its('stdout') { should match(%r{^\s*\*\*\* .+\n\s+\d+ https://mirror\.mariadb\.org/repo/#{Regexp.escape(version.strip)}/debian trixie/main }) }
  end
end

describe command('mysqld -V') do
  its('stdout') { should match(/mysqld  Ver #{version}\.\d+-MariaDB/) }
  its('exit_status') { should eq 0 }
end

describe service('mysql') do
  it { should be_installed }
  it { should be_enabled }
  it { should be_running }
end

include_controls 'client_install'
