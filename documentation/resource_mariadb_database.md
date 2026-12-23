# mariadb_database

Manage databases and execute SQL queries on them. It works by establishing a control connection to the MariaDB server using the mariadb client (be sure it is installed before using this resource).

## Actions

- create - (default) to create a named database
- drop - to drop a named database
- query - to execute a SQL query

## Properties

Name              | Types             | Description                                                  | Default                                   | Required?
----------------- | ----------------- | ------------------------------------------------------------ | ----------------------------------------- | ---------
`user`            | String            | the username of the control connection                       | `root`                                    | no
`password`        | String            | password of the user used to connect to                      | `node['mariadb']['server_root_password']` | no
`host`            | String            | host to connect to                                           | `localhost`                               | no
`port`            | String            | port of the host to connect to                               | `node['mariadb']['mysqld']['port']`       | no
`database_name`   | String            | the name of the database to manage                           | `name` if not specified                   | no
`encoding`        | String            |                                                              | `utf8`                                    | no
`collation`       | String            |                                                              | `utf8_general_ci`                         | no
`socket`          | String            | Local Unix socket path                                       | Platform default                          | no
`use_ssl`         | Boolean           | Request TLS with server certificate verification             | false                                     | no
`ssl_ca`          | String            | Path to a CA certificate file, enables TLS                   | Client default                            | no
`query_timeout`   | Integer           | Positive client timeout in seconds per SQL command           | ShellOut default                          | no
`query_database`  | String            | Database to select for the query action                      | none                                      | no
`sql`             | String            | The SQL query to execute                                     |                                           | no

For `localhost`, set `socket` to override the platform socket. For TCP connections, set `host` to the server hostname or IP address.

### Examples

```ruby
# Create a database
mariadb_database 'wordpress-cust01' do
  host '127.0.0.1'
  user 'root'
  password node['wordpress-cust01']['mysql']['initial_root_password']
  action :create
end

# Drop a database
mariadb_database 'baz' do
  action :drop
end

# Query a database
mariadb_database 'flush the privileges' do
  sql 'flush privileges'
  action :query
end
```

The `query` action selects a database only when you set `query_database`. It does not return query results.

```ruby
mariadb_database 'refresh reports' do
  host 'db.example.org'
  ssl_ca '/etc/mysql/ca.pem'
  query_timeout 1200
  query_database 'reports'
  sql 'CALL refresh_reports()'
  action :query
end
```
