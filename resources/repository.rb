# frozen_string_literal: true
#
# Cookbook:: mariadb
# Resource:: repository
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
provides :mariadb_repository
unified_mode true

property :version,            String, default: '11.4'
property :enable_mariadb_org, [true, false], default: true
property :yum_gpg_key_uri,    String, default: 'https://mirror.mariadb.org/yum/RPM-GPG-KEY-MariaDB'
property :apt_gpg_keyserver,  String, default: 'keyserver.ubuntu.com'
property :apt_gpg_key,        String, default: lazy {
  if node['lsb']['codename'] == 'buster' || node['lsb']['codename'] == 'buster/sid'
    'F1656F24C74CD1D8'
  elsif platform?('ubuntu') && node['platform_version'].to_i < 9
    'CBCB082A1BB943DB'
  else
    'F1656F24C74CD1D8'
  end
}
property :apt_key_proxy,      [String, false], default: false
property :apt_repository_uri, String, default: 'https://mirror.mariadb.org/repo'

action :add do
  case node['platform_family']

  when 'rhel', 'fedora'
    remote_file "/etc/pki/rpm-gpg/RPM-GPG-KEY-MariaDB-#{new_resource.version}" do
      source new_resource.yum_gpg_key_uri
    end

    # yum repository workaround for CentOS 8 and RHEL 8
    # https://jira.mariadb.org/browse/MDEV-20673
    opts = {}
    if platform_family?('rhel') && node['platform_version'].to_f >= 8
      opts[:module_hotfixes] = 1
    end

    yum_repository "MariaDB #{new_resource.version}" do
      repositoryid "mariadb#{new_resource.version}"
      description "MariaDB.org #{new_resource.version}"
      baseurl     "https://dlm.mariadb.com/repo/mariadb-server/#{new_resource.version}/yum/#{yum_repo_platform_string}"
      enabled new_resource.enable_mariadb_org
      options opts
      gpgcheck    true
      gpgkey      "file:///etc/pki/rpm-gpg/RPM-GPG-KEY-MariaDB-#{new_resource.version}"
    end

  when 'debian'
    use_vendor_key = platform?('debian') && node['platform_version'].to_i >= 13 &&
                     !new_resource.property_is_set?(:apt_gpg_key) && !new_resource.property_is_set?(:apt_gpg_keyserver) &&
                     !new_resource.apt_key_proxy
    unless use_vendor_key
      apt_update
      package 'apt-transport-https'
    end
    package 'dirmngr' if (platform?('ubuntu') && node['platform_version'].to_i >= 9) || (platform?('ubuntu') && node['platform_version'].to_i >= 18)

    directory '/etc/apt/keyrings' do
      mode '0755'
    end

    repo_uri = "#{new_resource.apt_repository_uri}/#{new_resource.version}/#{node['platform']}"
    key_path = '/etc/apt/keyrings/mariadb_org_repository.asc'
    if use_vendor_key
      signing_key = remote_file key_path do
        source 'https://mariadb.org/mariadb_release_signing_key.pgp'
        checksum '00adb387f4c12e8982cfc28165d225695621494354cd58108c6845063bfb74b5'
        mode '0644'
      end
    end

    repository = apt_repository 'mariadb_org_repository' do
      uri repo_uri
      components ['main']
      if use_vendor_key
        signed_by key_path
        cache_rebuild false
      else
        keyserver new_resource.apt_gpg_keyserver
        key new_resource.apt_gpg_key
        key_proxy new_resource.apt_key_proxy
        cache_rebuild true
      end
    end

    if use_vendor_key
      # apt_repository ignores refresh failures. Retry if the vendor index is missing.
      execute 'refresh MariaDB package indexes' do
        command 'apt-get -q --error-on=any update'
        default_env true
        only_if do
          signing_key.updated_by_last_action? || repository.updated_by_last_action? ||
            !shell_out('apt-cache', 'policy', 'mariadb-client').stdout.include?(repo_uri)
        end
      end
      apt_update
    end
  else
    raise "The platform_family '#{node['platform_family']}' or platform '#{node['platform']}' is not supported by the mariadb_repository resource. If you believe this platform can/should be supported by this resource please file and issue or open a pull request at https://github.com/sous-chefs/mariadb"
  end
end

action_class do
  include MariaDBCookbook::Helpers
end
