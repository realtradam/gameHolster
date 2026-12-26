class RemoveFilepathFromActiveStorageBlobs < ActiveRecord::Migration[8.1]
  def up
    old_games = select_value(<<~SQL)
      SELECT count(DISTINCT record_id) FROM active_storage_attachments
      WHERE record_type = 'Game' AND name IN ('game_files', 'zip')
    SQL
    if old_games.positive?
      raise "#{old_games} game(s) still have their files in Active Storage, where they can't be served any more. " \
            "Archive and delete these games, then migrate again."
    end

    remove_column :active_storage_blobs, :filepath
  end

  def down
    add_column :active_storage_blobs, :filepath, :string, null: false, default: ""
  end
end
