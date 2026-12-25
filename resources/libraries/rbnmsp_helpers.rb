module Rbnmsp
  module Helpers
    # Where rb_create_nmsp_keys.sh leaves the keystore it makes, in the local copy of this cookbook
    NMSP_LOCAL_KEYSTORE = '/var/chef/cookbooks/rb-nmsp/files/default/aes.keystore'.freeze

    # Makes the nmsp keys of the cluster, uploads them (data bag passwords/nmspd-key-hashes and
    # the keystore in this cookbook) and logs the command to authorize them in the WLCs
    def make_nmsp_keys
      execute 'Configure service keys' do
        command '/usr/lib/redborder/bin/rb_create_nmsp_keys.sh -fu &>> /var/log/configure_nmsp_keys.log'
        action :nothing
      end.run_action(:run)

      Chef::Log.info('rb-nmsp service keys has been configured')
    rescue => e
      Chef::Log.error("rb-nmsp service keys could not be configured: #{e.message}")
    end

    # Loads a data bag item that may not exist and returns nil when it does not.
    # Chef's data_bag_item logs an ERROR for any failure before it raises, also
    # when an optional item just does not exist, so every chef-client run showed
    # misleading errors. Other failures (no permission, server down) are still
    # logged as an error, and also return nil, as before. An encrypted item is
    # decrypted here, so a wrong secret is logged and returns nil too.
    def optional_data_bag_item(bag, item)
      loaded = Chef::DataBagItem.load(bag, item) # rubocop:disable Chef/Modernize/DatabagHelpers
      return loaded unless encrypted?(loaded.raw_data)

      decrypted = data_bag_item(bag, item)
      decrypted.to_hash
      decrypted
    rescue Net::HTTPClientException => e
      return if e.response&.code == '404'

      Chef::Log.error("Failed to load data bag item #{bag}/#{item}: #{e.message}")
      nil
    rescue StandardError => e
      Chef::Log.error("Failed to load data bag item #{bag}/#{item}: #{e.message}")
      nil
    end
  end
end
