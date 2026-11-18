class User < ApplicationRecord
  # Reader settings. reader_controller.js maps each font name to a CSS font stack.
  READER_FONTS = %w[ serif sans mono ].freeze
  READER_THEMES = %w[ system light sepia dark ].freeze
  READER_FLOWS = %w[ paged scroll ].freeze
  READER_FONT_SIZES = 80..200

  has_secure_password
  has_many :books, dependent: :destroy
  has_many :sessions, dependent: :destroy

  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :name, presence: true, length: { maximum: 50 }
  validates :email, presence: true, uniqueness: true, length: { maximum: 255 },
                    format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :reader_font, inclusion: { in: READER_FONTS }
  validates :reader_theme, inclusion: { in: READER_THEMES }
  validates :reader_flow, inclusion: { in: READER_FLOWS }
  validates :reader_font_size, numericality: { only_integer: true, in: READER_FONT_SIZES }
  # has_secure_password ignores a blank new password, which would report a change that didn't happen.
  validates :password, presence: true, on: :password_change
end
