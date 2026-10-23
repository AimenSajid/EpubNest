class Bookmark < ApplicationRecord
  belongs_to :book

  validates :location, presence: true, length: { maximum: 1000 }, uniqueness: { scope: :book_id, message: "is already bookmarked" }
  validates :label, presence: true, length: { maximum: 255 }
  validates :note, length: { maximum: 1000 }
  validates :progress, numericality: { only_integer: true, in: 0..100 }

  scope :in_reading_order, -> { order(:progress, :created_at) }

  # What the reader needs to list a bookmark and jump to it.
  def as_json(*) = super(only: %i[ id location label progress note ])
end
