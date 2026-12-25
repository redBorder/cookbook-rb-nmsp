# Cookbook:: rbnmsp
# Provider:: config

include Rbnmsp::Helpers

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

    # Retrieve databag data. Proxies can not read the passwords data bag and do
    # not use it: postgresql is only enabled in managers and they make their own keys
    db_redborder = {}
    nmsp_keys = nil
    keystore = nil
    unless mode == 'proxy'
      db_redborder = (optional_data_bag_item('passwords', 'db_redborder') || {}).to_hash
      nmsp_keys = optional_data_bag_item('passwords', 'nmspd-key-hashes')

      # The first manager with redborder-nmsp makes the keys of the cluster here, before
      # the keystore is copied: done later, in configure_keys, the service started without
      # it and failed until the next chef-client run
      if nmsp_keys.nil?
        make_nmsp_keys
        nmsp_keys = optional_data_bag_item('passwords', 'nmspd-key-hashes')
      end

      keystore = nmsp_keystore if nmsp_keys
    end

    unless db_redborder.empty?
      psql_name = db_redborder['database']
      psql_user = db_redborder['username']
      psql_password = db_redborder['pass']
      psql_port = db_redborder['port']
    end

    template '/etc/redborder-nmsp/config.yaml' do
      source 'rb-nmsp_config.yml.erb'
      cookbook 'rbnmsp'
      owner 'redborder-nmsp'
      group 'redborder-nmsp'
      mode '0640'
      retries 2
      variables(zk_hosts: hosts,
                flow_nodes: flow_nodes,
                cloudproxy_nodes: proxy_nodes,
                db_name: psql_name,
                db_hostname: db_redborder['hostname'],
                db_pass: psql_password,
                db_username: psql_user,
                db_port: psql_port,
                mode: mode)
      notifies :restart, 'service[redborder-nmsp]', :delayed
      action :create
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

    if keystore
      file NMSP_KEYSTORE do
        content keystore
        owner 'redborder-nmsp'
        group 'redborder-nmsp'
        mode '0640'
        # it has the private key: do not print its diff in the chef-client log
        sensitive true
        notifies :restart, 'service[redborder-nmsp]', :delayed
      end
    # Keys made by an older rb_create_nmsp_keys.sh, whose keystore is not in passwords/nmspd-keystore
    # yet: the manager that made them has it in its local copy of this cookbook (the cookbook of
    # the run that made them does not have it yet), the others get it from this cookbook
    elsif nmsp_keys && ::File.size?(NMSP_OLD_LOCAL_KEYSTORE)
      remote_file NMSP_KEYSTORE do
        source "file://#{NMSP_OLD_LOCAL_KEYSTORE}"
        owner 'redborder-nmsp'
        group 'redborder-nmsp'
        mode '0640'
        # it has the private key: do not print its diff in the chef-client log
        sensitive true
        ignore_failure true
        notifies :restart, 'service[redborder-nmsp]', :delayed
      end
    elsif nmsp_keys
      cookbook_file NMSP_KEYSTORE do
        source 'aes.keystore'
        cookbook 'rbnmsp'
        owner 'redborder-nmsp'
        group 'redborder-nmsp'
        mode '0640'
        # it has the private key: do not print its diff in the chef-client log
        sensitive true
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
  # :add already makes them in managers, this is for a configure_keys without :add
  elsif optional_data_bag_item('passwords', 'nmspd-key-hashes').nil?
    make_nmsp_keys
  end
end
