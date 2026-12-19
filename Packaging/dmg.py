"""Finder layout for dmgbuild, run from the repository root."""
files = [".build/Dawn Chorus.app"]
symlinks = {"Applications": "/Applications"}
icon = "Resources/Dawn.icns"
background = ".build/install.png"
window_rect = ((160, 120), (640, 390))
icon_locations = {"Dawn Chorus.app": (166, 175), "Applications": (474, 175)}
icon_size = 108
text_size = 14
default_view = "icon-view"
show_toolbar = False
show_status_bar = False
show_pathbar = False
show_sidebar = False
format = "UDZO"
