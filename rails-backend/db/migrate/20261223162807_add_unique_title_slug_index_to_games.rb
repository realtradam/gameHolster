class AddUniqueTitleSlugIndexToGames < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL
      UPDATE games SET "titleSlug" = 'game-' || id WHERE "titleSlug" IS NULL OR "titleSlug" = '';
    SQL
    execute <<~SQL
      UPDATE games SET "titleSlug" = games."titleSlug" || '-' || games.id
      FROM (SELECT id, row_number() OVER (PARTITION BY user_id, "titleSlug"
            ORDER BY (status = 1) DESC NULLS LAST, id) AS position FROM games) ranked
      WHERE ranked.id = games.id AND ranked.position > 1;
    SQL
    add_index :games, [:user_id, :titleSlug], unique: true
  end

  def down
    remove_index :games, [:user_id, :titleSlug]
  end
end
