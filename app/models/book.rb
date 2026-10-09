class Book < ApplicationRecord
  MAX_EPUB_SIZE = 50.megabytes
  # Some EPUBs are detected as plain zips; read_metadata then proves they really are EPUBs.
  EPUB_CONTENT_TYPES = %w[ application/epub+zip application/zip ].freeze

  include Readable

  belongs_to :user
  has_one_attached :epub

  # Fills the title, author and checksum from the uploaded file before they're validated.
  before_validation :read_metadata, on: :create

  validates :title, presence: true, length: { maximum: 255 }
  validates :author, length: { maximum: 255 }
  validate :epub_must_be_valid

  scope :recent, -> { order(created_at: :desc) }

  def byline = author.presence || "Unknown author"

  private

  def read_metadata
    self.epub_checksum = epub.checksum if epub.attached?
    file = attachment_changes["epub"].try(:attachable)
    return unless file.respond_to?(:path)

    metadata = epub_metadata(file.path)
    self.title = [ title, metadata["title"], File.basename(file.original_filename.to_s, ".*") ].find(&:present?)&.truncate(255)
    self.author = [ author, metadata["creator"] ].find(&:present?)&.truncate(255)
  end

  # An EPUB is a zip whose META-INF/container.xml points at the package file holding its metadata.
  def epub_metadata(path)
    Zip::File.open(path) do |zip|
      package = read_xml(zip, read_xml(zip, "META-INF/container.xml").at("rootfile")&.[]("full-path").to_s)
      %w[ title creator ].index_with { |field| package.at("metadata #{field}")&.text&.squish }
    end
  rescue Zip::Error, Errno::ENOENT
    # A flag rather than errors.add, because validation clears errors added before it runs.
    @unreadable = true
    {}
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
