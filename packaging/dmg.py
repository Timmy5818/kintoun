# dmgbuild 的設定：打開後左邊是 App、右邊是「應用程式」資料夾，拖過去就裝好（兩個功能都有）
app = defines['app']
files = [(app, 'Kumohane AI.app')]
symlinks = {'Applications': '/Applications'}
icon = defines['icon']
background = defines['bg']
window_rect = ((240, 200), (640, 400))
default_view = 'icon-view'
show_toolbar = show_status_bar = show_pathbar = show_sidebar = show_tab_view = False
icon_size = 128
text_size = 14
icon_locations = {'Kumohane AI.app': (170, 200), 'Applications': (470, 200)}
