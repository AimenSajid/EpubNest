module ApplicationHelper
  # Nav bar link, underlined when it points at the current section.
  def nav_link(name, target, active: false)
    link_to name, target, class: active ? "tab tab-active" : "tab"
  end

  # One of the All / Unread / Read tabs on the links page. A nil filter means "All".
  def filter_tab(name, filter)
    nav_link name, links_path(filter:), active: params[:filter].presence == filter
  end
end
