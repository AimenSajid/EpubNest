class Book < ApplicationRecord
  MAX_EPUB_SIZE = 50.megabytes
  # Some EPUBs are detected as plain zips; read_metadata then proves they really are EPUBs.
  EPUB_CONTENT_TYPES = %w[ application/epub+zip application/zip ].freeze
  # Images every browser shows; anything else, or anything bigger, leaves the book without a cover.
  COVER_CONTENT_TYPES = %w[ image/jpeg image/png image/gif image/webp ].freeze
  MAX_COVER_SIZE = 5.megabytes
  # The values ?filter= accepts, mapped to the scope each one applies.
  FILTERS = { "unread" => :unread, "read" => :already_read }.freeze

  belongs_to :user
  has_one_attached :epub
  # Twice the widest the library shows a cover, so it stays sharp on high-density screens.
  has_one_attached :cover do |attachable|
    attachable.variant :thumb, resize_to_limit: [ 400, 600 ]
  end
  has_many :bookmarks, dependent: :destroy

  # Fills the title, author, cover and checksum from the uploaded file before they're validated.
  before_validation :read_metadata, on: :create
  # Only when progress reaches 100, so marking a finished book unread by hand sticks until you finish it again.
  before_save -> { self.read = true }, if: -> { will_save_change_to_progress?(to: 100) }

  validates :title, presence: true, length: { maximum: 255 }
  validates :author, length: { maximum: 255 }
  validates :location, length: { maximum: 1000 }
  validates :progress, numericality: { only_integer: true, in: 0..100 }
  validate :epub_must_be_valid

  scope :recent, -> { order(created_at: :desc) }
  scope :unread, -> { where(read: false) }
  # Not :read, which would clash with the attribute.
  scope :already_read, -> { where(read: true) }

  # Unknown filters fall back to every book, so a hand-edited URL never errors.
  def self.filtered(name) = FILTERS.key?(name) ? public_send(FILTERS[name]) : all

  def byline = author.presence || "Unknown author"

  private

  def read_metadata
    self.epub_checksum = epub.checksum if epub.attached?
    file = attachment_changes["epub"].try(:attachable)
    return unless file.respond_to?(:path)

    metadata = epub_metadata(file.path)
    self.title = [ title, metadata["title"], File.basename(file.original_filename.to_s, ".*") ].find(&:present?)&.truncate(255)
    self.author = [ author, metadata["creator"] ].find(&:present?)&.truncate(255)
    cover.attach(metadata["cover"]) if metadata["cover"]
  end

  # An EPUB is a zip whose META-INF/container.xml points at the package file holding its metadata.
  def epub_metadata(path)
    Zip::File.open(path) do |zip|
      package_path = read_xml(zip, "META-INF/container.xml").at("rootfile")&.[]("full-path").to_s
      package = read_xml(zip, package_path)
      %w[ title creator ].index_with { |field| package.at("metadata #{field}")&.text&.squish }
        .merge("cover" => cover_image(zip, package, File.dirname(package_path)))
    end
  rescue Zip::Error, Errno::ENOENT
    # A flag rather than errors.add, because validation clears errors added before it runs.
    @unreadable = true
    {}
  end

  # EPUB 3 marks the cover in the package's manifest; EPUB 2 names its manifest id in a meta tag.
  # Its href is relative to the package file. A missing or odd cover is skipped, not an unreadable book.
  def cover_image(zip, package, dir)
    id = package.at("metadata meta[name='cover']")&.[]("content")
    item = package.at("manifest item[properties~='cover-image']") || package.css("manifest item").find { it["id"] == id }
    return unless item && COVER_CONTENT_TYPES.include?(item["media-type"])

    entry = zip.find_entry(Pathname(dir).join(URI.decode_uri_component(item["href"].to_s)).cleanpath.to_s)
    { io: StringIO.new(entry.get_input_stream.read), filename: File.basename(entry.name) } if entry && entry.size <= MAX_COVER_SIZE
  end

  def read_xml(zip, name) = Nokogiri::XML(zip.read(name)).remove_namespaces!

  def epub_must_be_valid
    if !epub.attached?
      errors.add(:epub, :blank)
    elsif EPUB_CONTENT_TYPES.exclude?(epub.content_type)
      errors.add(:epub, "must be an EPUB file")
    elsif epub.byte_size > MAX_EPUB_SIZE
      errors.add(:epub, "must be smaller than #{MAX_EPUB_SIZE / 1.megabyte} MB")
    elsif @unreadable
      errors.add(:epub, "isn't a readable EPUB file")
    elsif Book.where(user_id:, epub_checksum:).where.not(id:).exists?
      errors.add(:epub, "is already in your library")
    end
  end
end
