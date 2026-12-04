# Cookbook:: rbnmsp
# Provider:: config

action :add do
  begin
    config_dir = new_resource.config_dir
    flow_nodes = new_resource.flow_nodes
    proxy_nodes = new_resource.proxy_nodes
    memory = new_resource.memory
    hosts = new_resource.hosts
    mode = new_resource.mode

    dnf_package 'redborder-nmsp' do
      action :upgrade
    end

    group 'redborder-nmsp' do
      system true
      action :create
    end

    user 'redborder-nmsp' do
      system true
      shell '/sbin/nologin'
      home '/'
      group 'redborder-nmsp'
      action :create
    end

    directory config_dir do
      owner 'redborder-nmsp'
      group 'redborder-nmsp'
      mode '0750'
      action :create
    end

    # Retrieve databag data
    begin
      db_redborder = data_bag_item('passwords', 'db_redborder', '/etc/chef/encrypted_data_bag_secret').to_hash
    rescue
      db_redborder = {}
    end

    unless db_redborder.empty?
      psql_name = db_redborder['database']
      psql_user = db_redborder['username']
      psql_password = OpenBao.ref('db_redborder', 'pass') if node.role?('manager')
      psql_port = db_redborder['port']
    end

    nmsp_vars = { zk_hosts: hosts, flow_nodes: flow_nodes, cloudproxy_nodes: proxy_nodes, db_name: psql_name,
                  db_hostname: db_redborder['hostname'], db_pass: psql_password, db_username: psql_user,
                  db_port: psql_port, mode: mode }
    if node.role?('manager')
      openbao_secret_file 'redborder-nmsp-config' do
        source 'rb-nmsp_config.yml.erb'
        cookbook 'rbnmsp'
        variables(nmsp_vars)
        destination '/run/rb-secrets/redborder-nmsp/config.yaml'
        owner 'root'
        group 'redborder-nmsp'
        mode '0640'
        unit 'redborder-nmsp'
      end

      link '/etc/redborder-nmsp/config.yaml' do
        to '/run/rb-secrets/redborder-nmsp/config.yaml'
        notifies :restart, 'service[redborder-nmsp]', :delayed
      end
    else
      # sensors have no OpenBao agent; they do not use PostgreSQL either
      openbao_secret_file 'redborder-nmsp-config' do
        source 'rb-nmsp_config.yml.erb'
        cookbook 'rbnmsp'
        destination '/run/rb-secrets/redborder-nmsp/config.yaml'
        unit 'redborder-nmsp'
        action :remove
      end

      link '/etc/redborder-nmsp/config.yaml' do
        action :delete
        only_if { ::File.symlink?('/etc/redborder-nmsp/config.yaml') }
      end

      template '/etc/redborder-nmsp/config.yaml' do
        source 'rb-nmsp_config.yml.erb'
        cookbook 'rbnmsp'
        owner 'redborder-nmsp'
        group 'redborder-nmsp'
        mode '0640'
        retries 2
        variables(nmsp_vars)
        notifies :restart, 'service[redborder-nmsp]', :delayed
      end
    end

    link '/etc/redborder-nmsp/config.yml' do
      to '/etc/redborder-nmsp/config.yaml'
      owner 'redborder-nmsp'
      group 'redborder-nmsp'
    end

    template '/etc/sysconfig/redborder-nmsp' do
      source 'rb-nmsp_sysconfig.erb'
      cookbook 'rbnmsp'
      owner 'root'
      group 'root'
      mode '0644'
      retries 2
      variables(memory: memory)
      notifies :restart, 'service[redborder-nmsp]', :delayed
    end

    begin
      nmsp_keys = data_bag_item('passwords', 'nmspd-key-hashes')
    rescue
      nmsp_keys = nil
    end

    if nmsp_keys
      cookbook_file '/etc/redborder-nmsp/aes.keystore' do
        source 'aes.keystore'
        cookbook 'rbnmsp'
        owner 'redborder-nmsp'
        group 'redborder-nmsp'
        mode '0640'
        ignore_failure true
        notifies :restart, 'service[redborder-nmsp]', :delayed
      end
    end

    service 'redborder-nmsp' do
      service_name 'redborder-nmsp'
      ignore_failure true
      supports status: true, reload: true, restart: true
      action [:enable, :start]
    end

    Chef::Log.info('cookbook redborder-nmsp has been processed.')
  rescue => e
    Chef::Log.error(e.message)
  end
end

action :remove do
  begin
    service 'redborder-nmsp' do
      service_name 'redborder-nmsp'
      supports status: true, restart: true, start: true, enable: true, disable: true
      action [:disable, :stop]
    end
    Chef::Log.info('cookbook redborder-nmsp has been processed.')
  rescue => e
    Chef::Log.error(e.message)
  end
end

action :register do
  begin
    unless node['redborder-nmsp']['registered']
      query = {}
      query['ID'] = "redborder-nmsp-#{node['hostname']}"
      query['Name'] = 'redborder-nmsp'
      query['Address'] = "#{node['ipaddress']}"
      query['Port'] = 16113
      json_query = Chef::JSONCompat.to_json(query)

      execute 'Register service in consul' do
        command "curl -X PUT http://localhost:8500/v1/agent/service/register -d '#{json_query}' &>/dev/null"
        action :nothing
      end.run_action(:run)

      node.normal['rb-nmsp']['registered'] = true
    end
    Chef::Log.info('redborder-nmsp service has been registered in consul')
  rescue => e
    Chef::Log.error(e.message)
  end
end

action :deregister do
  begin
    if node['redborder-nmsp']['registered']
      execute 'Deregister service in consul' do
        command "curl -X PUT http://localhost:8500/v1/agent/service/deregister/redborder-nmsp-#{node['hostname']} &>/dev/null"
        action :nothing
      end.run_action(:run)

      node.normal['rb-nmsp']['registered'] = false
    end
    Chef::Log.info('redborder-nmsp service has been deregistered from consul')
  rescue => e
    Chef::Log.error(e.message)
  end
end

action :configure_keys do
  # Proxies can not read the passwords data bag and do not get the manager keystore,
  # they generate their own keys locally only the first time (the WLCs must trust them)
  if new_resource.mode == 'proxy'
    begin
      service 'redborder-nmsp' do
        service_name 'redborder-nmsp'
        ignore_failure true
        action :nothing
      end

      execute 'Configure local service keys' do
        command '/usr/lib/redborder/bin/rb_create_local_nmsp_keys.sh -f &>> /var/log/configure_nmsp_keys.log'
        only_if { ::File.exist?('/usr/lib/redborder/bin/rb_create_local_nmsp_keys.sh') }
        not_if { ::File.exist?('/etc/redborder-nmsp/aes.keystore') }
        ignore_failure true
        notifies :restart, 'service[redborder-nmsp]', :delayed
      end
    rescue => e
      Chef::Log.error(e.message)
    end
  else
    begin
      nmsp_keys = data_bag_item('passwords', 'nmspd-key-hashes')
    rescue
      nmsp_keys = nil
    end

    begin
      if nmsp_keys.nil?
        execute 'Configure service keys' do
          command '/usr/lib/redborder/bin/rb_create_nmsp_keys.sh -fu &>> /var/log/configure_nmsp_keys.log'
          action :nothing
        end.run_action(:run)

        Chef::Log.info('rb-nmsp service keys has been configured')
      end
    rescue => e
      Chef::Log.error(e.message)
    end
  end
end
