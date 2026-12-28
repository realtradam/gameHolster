class ReplaceGithubTokenWithLoginSessionOnUsers < ActiveRecord::Migration[8.1]
  def change
    remove_column :users, :access_token_digest, :string
    remove_column :users, :user_data, :json
    add_column :users, :provider, :string, null: false
    add_column :users, :session_token, :string, null: false
    add_index :users, [:provider, :identifier], unique: true
    add_index :users, :session_token, unique: true
    add_index :users, :user_name, unique: true
  end
end
