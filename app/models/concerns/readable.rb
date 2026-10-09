# Records with a `read` flag that a list page can filter with ?filter=unread|read.
module Readable
  extend ActiveSupport::Concern

  # The values ?filter= accepts, mapped to the scope each one applies.
  FILTERS = { "unread" => :unread, "read" => :already_read }.freeze

  included do
    scope :unread, -> { where(read: false) }
    scope :already_read, -> { where(read: true) }
  end

  class_methods do
    # Unknown filters fall back to every record, so a hand-edited URL never errors.
    def filtered(name) = FILTERS.key?(name) ? public_send(FILTERS[name]) : all
  end
end
