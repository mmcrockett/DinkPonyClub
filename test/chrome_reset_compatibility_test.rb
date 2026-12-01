require 'application_system_test_case'

class ChromeResetCompatibilityTest < ActiveSupport::TestCase
  class RecordingDriver
    prepend ChromeResetCompatibility

    attr_reader :command, :params

    def execute_cdp(command, params = {})
      @command = command
      @params = params
    end
  end

  test 'replaces the wildcard storage reset with browser cookie cleanup' do
    driver = RecordingDriver.new
    driver.send(:execute_cdp, 'Storage.clearDataForOrigin', origin: '*', storageTypes: 'cookies,local_storage')

    assert_equal 'Network.clearBrowserCookies', driver.command
    assert_empty driver.params
  end

  test 'passes other CDP commands through unchanged' do
    driver = RecordingDriver.new
    driver.send(:execute_cdp, 'Storage.clearDataForOrigin', origin: 'https://example.test', storageTypes: 'cookies')

    assert_equal 'Storage.clearDataForOrigin', driver.command
    assert_equal({ origin: 'https://example.test', storageTypes: 'cookies' }, driver.params)
  end
end
