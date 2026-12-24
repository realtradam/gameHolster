require "zip"

class Game < ApplicationRecord
  enum :status, { draft: 0, published: 1 }
  belongs_to :user
  has_many_attached :game_files
  has_one_attached :zip
  has_one_attached :card_img
  has_one_attached :char_img
  has_one_attached :title_img
  has_and_belongs_to_many :tags

  TITLE_TAKEN_MESSAGE = "is too similar to one of your other games"

  before_validation :set_title_slug, on: :create
  validates :title, presence: true, length: { maximum: 200 }, on: :create
  validates :title, :description, :github_link, :img_rendering,
            format: { without: /\0/, message: "can't contain null characters" }, on: :create
  validate :title_gives_an_unused_slug, on: :create

  def save_zip(zip)
      Zip::File.open(zip, restore_permissions: false) do |zipfile|

        zipfile.each do |entry|
          if entry.file?
            path_name = entry.name.rpartition('/')
            name_extension = path_name.last.rpartition('.')

            Tempfile.open([name_extension.first, name_extension[1] + name_extension.last]) do |temp_file|
              zipfile.extract(entry, File.basename(temp_file.path), destination_directory: File.dirname(temp_file.path)) { true }
              self.game_files.attach(io: File.open(temp_file.path), filename: path_name.last)
              self.game_files.last.blob.filepath = path_name.first.delete_suffix('/').delete_prefix('/')

              self.game_files.last.blob.save 
            end

          end
        end
      end

  end

  private

  def set_title_slug
    self.titleSlug = title.to_s.unicode_normalize(:nfc)
                          .gsub(/[^[:ascii:]]/) { |char| I18n.transliterate(char, replacement: char) }
                          .gsub(/[^\p{L}\p{M}\p{N}_-]+/, "-").squeeze("-").gsub(/\A-|-\z/, "").downcase
  end

  def title_gives_an_unused_slug
    return if errors.include?(:title)

    if !titleSlug.match?(/[\p{L}\p{N}]/)
      errors.add(:title, "needs at least one letter or digit")
    elsif Game.exists?(user_id: user_id, titleSlug: titleSlug)
      errors.add(:title, TITLE_TAKEN_MESSAGE)
    end
  end
end
