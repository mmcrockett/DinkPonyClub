require 'test_helper'

class EloSettingTest < ActiveSupport::TestCase
  test 'the global setting starts at the existing K factor' do
    setting = EloSetting.current

    assert_equal EloSetting::DEFAULT_K_FACTOR, setting.k_factor
    assert_not setting.dynamic?
    assert_equal setting, EloSetting.current
  end

  test 'K factor must stay within the slider range' do
    setting = EloSetting.current

    assert setting.update(k_factor: 5)
    assert setting.update(k_factor: 30)
    assert_not setting.update(k_factor: 4)
    assert_not setting.update(k_factor: 31)
  end

  test 'dynamic accepts booleans and checkbox values but rejects invalid raw input' do
    setting = EloSetting.current

    [true, false, 1, 0, '1', '0'].each { |value| assert setting.update(dynamic: value) }
    [nil, '', 'invalid'].each { |value| assert_not setting.update(dynamic: value) }
  end

  test 'reading an existing setting does not attempt an insert' do
    EloSetting.current
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] }

    ActiveSupport::Notifications.subscribed(callback, 'sql.active_record') { EloSetting.current }

    assert_empty queries.grep(/\bINSERT\b/i)
  end
end
