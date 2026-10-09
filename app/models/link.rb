class Link < ApplicationRecord
  include Readable

  belongs_to :user

  normalizes :url, with: ->(url) { url.strip }

  validates :title, presence: true, length: { maximum: 255 }
  validates :url, presence: true, length: { maximum: 2048 },
                  format: { with: /\A#{URI::DEFAULT_PARSER.make_regexp(%w[ http https ])}\z/, message: "must start with http:// or https://" },
                  uniqueness: { scope: :user_id, message: "is already on your list" }
  validates :note, length: { maximum: 1000 }

  scope :recent, -> { order(created_at: :desc) }

  # The JSON shape of a link. Lists are private, so user_id is left out.
  def as_json(options = nil)
    super({ only: %i[ id title url note read created_at updated_at ], methods: :host }.merge(options || {}))
  end

  # "example.com" for display. Falls back to the full URL if it can't be parsed.
  def host
    URI.parse(url).host
  rescue URI::InvalidURIError
    url
  end
end
