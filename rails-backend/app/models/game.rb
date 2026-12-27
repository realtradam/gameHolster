class Game < ApplicationRecord
  IMAGE_TYPES = %w[card char title].freeze
  IMAGE_FORMATS = %w[avif webp].freeze

  enum :status, { draft: 0, published: 1 }
  belongs_to :user
  has_one_attached :card_img, dependent: :purge
  has_one_attached :char_img, dependent: :purge
  has_one_attached :title_img, dependent: :purge
  IMAGE_TYPES.product(IMAGE_FORMATS).each do |type, format|
    has_one_attached :"#{type}_#{format}", dependent: :purge
  end
  has_and_belongs_to_many :tags

  TITLE_TAKEN_MESSAGE = "is too similar to one of your other games"

  before_validation :set_title_slug, on: :create
  validates :title, presence: true, length: { maximum: 200 }, on: :create
  validates :title, :description, :github_link, :img_rendering,
            format: { without: /\0/, message: "can't contain null characters" }, on: :create
  validate :title_gives_an_unused_slug, on: :create
  after_destroy_commit { GameFiles.delete(id) }

  def pixel_art?
    %w[pixelated crisp-edges].include?(img_rendering)
  end

  def save_with_files!(folder)
    new_id = nil
    complete = false
    transaction do
      save!
      new_id = id
      GameFiles.move_into_place(folder, new_id)
    end
    complete = true
  ensure
    if new_id && !complete
      GameFiles.delete(new_id)
      Game.find_by(id: new_id)&.destroy!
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
