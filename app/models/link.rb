class Link < ApplicationRecord
  # The values ?filter= accepts on a user's page, mapped to the scope each one applies.
  FILTERS = { "unread" => :unread, "read" => :already_read }.freeze

  belongs_to :user

  normalizes :url, with: ->(url) { url.strip }

  validates :title, presence: true, length: { maximum: 255 }
  validates :url, presence: true, length: { maximum: 2048 },
                  format: { with: /\A#{URI::DEFAULT_PARSER.make_regexp(%w[ http https ])}\z/, message: "must start with http:// or https://" },
                  uniqueness: { scope: :user_id, message: "is already on your list" }
  validates :note, length: { maximum: 1000 }

  scope :recent, -> { order(created_at: :desc) }
  scope :unread, -> { where(read: false) }
  scope :already_read, -> { where(read: true) }

  # Unknown filters fall back to every link, so a hand-edited URL never errors.
  def self.filtered(name) = FILTERS.key?(name) ? public_send(FILTERS[name]) : all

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
