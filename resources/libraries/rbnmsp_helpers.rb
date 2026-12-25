module Rbnmsp
  module Helpers
    require 'base64'

    NMSP_KEYSTORE = '/etc/redborder-nmsp/aes.keystore'.freeze
    NMSP_KEYS_SCRIPT = '/usr/lib/redborder/bin/rb_create_nmsp_keys.sh'.freeze
    # Where an older rb_create_nmsp_keys.sh left the keystore, in the local copy of this cookbook
    NMSP_OLD_LOCAL_KEYSTORE = '/var/chef/cookbooks/rb-nmsp/files/default/aes.keystore'.freeze

    # Makes the nmsp keys of the cluster, uploads them (encrypted item passwords/nmspd-keystore and
    # passwords/nmspd-key-hashes) and logs the command to authorize them in the WLCs
    def make_nmsp_keys
      execute 'Configure service keys' do
        command "#{NMSP_KEYS_SCRIPT} -fu &>> /var/log/configure_nmsp_keys.log"
        action :nothing
      end.run_action(:run)

      Chef::Log.info('rb-nmsp service keys has been configured')
    rescue => e
      Chef::Log.error("rb-nmsp service keys could not be configured: #{e.message}")
    end

    # The keystore of the cluster (it has the private key), from the encrypted item
    # passwords/nmspd-keystore. A keystore made before it existed is in this cookbook: the
    # first manager that has it (in redborder-nmsp or in the local copy of the cookbook where
    # it was made) uploads it to the item. Returns nil while it is not in the item
    def nmsp_keystore
      item = optional_data_bag_item('passwords', 'nmspd-keystore')
      if item.nil?
        old = [NMSP_KEYSTORE, NMSP_OLD_LOCAL_KEYSTORE].find { |f| ::File.size?(f) }
        # An older script has no -s and would make new keys, that the WLCs do not trust
        return unless old && ::File.read(NMSP_KEYS_SCRIPT).include?('STORE_KEYSTORE')

        execute 'Move the nmsp keystore to the data bag' do
          command "#{NMSP_KEYS_SCRIPT} -s #{old} &>> /var/log/configure_nmsp_keys.log"
          action :nothing
        end.run_action(:run)
        item = optional_data_bag_item('passwords', 'nmspd-keystore')
      end
      return unless item && item['aes_keystore']

      Base64.strict_decode64(item['aes_keystore'])
    rescue => e
      Chef::Log.error("The nmsp keystore could not be read from the data bag: #{e.message}")
      nil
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
