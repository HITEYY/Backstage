"""Finder layout loaded by dmgbuild from package_release.sh."""
import os

app = os.environ["BACKSTAGE_NOTARIZED_APP"]
files = [app]
symlinks = {"Applications": "/Applications"}
icon = os.path.join(app, "Contents", "Resources", "Icon.icns")
format = "UDZO"
window_rect = ((220, 165), (570, 320))
icon_locations = {"Backstage.app": (145, 133), "Applications": (425, 133)}
icon_size = 120
text_size = 15
default_view = "icon-view"
show_toolbar = False
show_status_bar = False
show_pathbar = False
show_sidebar = False
