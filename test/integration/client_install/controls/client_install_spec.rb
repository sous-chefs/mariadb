describe command('/usr/bin/mysql --help') do
  its('exit_status') { should eq 0 }
end

version = file('/tmp/mariadb_version').content

if os.name == 'debian' && os.release.to_i == 13
  describe command('apt-cache policy mariadb-client') do
    its('exit_status') { should eq 0 }
    its('stdout') { should match(/^\s*Installed: (\S+\+maria\S*)\s+Candidate: \1$/) }
    its('stdout') { should match(%r{^\s*\*\*\* .+\n\s+\d+ https://mirror\.mariadb\.org/repo/#{Regexp.escape(version.strip)}/debian trixie/main }) }
  end
end

describe command('/usr/bin/mysql -V') do
  case version.to_i
  when 11
    its('stdout') { should match(/mysql from #{version}\.\d+-MariaDB, client 15.2/) }
  else
    its('stdout') { should match(%r{\/usr\/bin\/mysql  Ver 15\.1 Distrib #{version}\.\d+-MariaDB}) }
  end
  its('exit_status') { should eq 0 }
end
