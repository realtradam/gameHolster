class User < ApplicationRecord
  has_secure_token :session_token
  generates_token_for(:upload, expires_in: 1.hour) { session_token.last(10) }
  validates :provider, :identifier, :user_name, presence: true
  has_many :games

  def self.sign_in(account)
    user = find_or_initialize_by(provider: account.provider, identifier: account.uid)
    return unless user.admin? || Rails.configuration.x.login_open

    user.update!(user_name: account.info.nickname) if user.new_record?
    user
  end

  def admin?
    "#{provider}:#{identifier}" == Rails.configuration.x.admin
  end
end
