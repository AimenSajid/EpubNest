module ApplicationHelper
  # Nav bar link, underlined when it points at the current section.
  def nav_link(name, target, active: false)
    link_to name, target, class: active ? "tab tab-active" : "tab"
  end

  # One of the library's All / Unread / Read tabs, keeping the rest of the URL. A nil filter means "All".
  def filter_tab(name, filter)
    nav_link name, url_for(filter:), active: params[:filter].presence == filter
  end
end
