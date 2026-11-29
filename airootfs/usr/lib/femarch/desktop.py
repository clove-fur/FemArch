#!/usr/bin/python
import os
import sys
from pathlib import Path
from shutil import copyfile
from subprocess import Popen, check_call, SubprocessError
from PyQt6.QtCore import Qt, QUrl, QTimer
from PyQt6.QtGui import QDesktopServices, QIcon, QPixmap
from PyQt6.QtWidgets import (
    QApplication, QDialog, QLabel, QLineEdit, QListWidget, QMessageBox,
    QPushButton, QPlainTextEdit, QFileDialog, QVBoxLayout,
)

ASSETS = Path("/usr/share/femarch")
HOME = Path.home() / ".config" / "femarch"
REPO = "https://github.com/jaydenderksderks-code/FemArch"
CHARS = ("😀 🙂 😂 💖 💜 🐈 ✨ 🌙 🎮 ♡ ♥ ☆ ★ ↑ ↓ ← → ↔ ✓ • :3 :33 UwU "
         "OwO ^w^ (^///^) (>w<) (>_<) (≧▽≦) (◕‿◕) (╥﹏╥)").split()


def launch(*args):
    try:
        Popen(args)
    except OSError as error:
        QMessageBox.critical(dialog, "FemArch", str(error))


def button(label, callback):
    item = QPushButton(label)
    item.clicked.connect(callback)
    layout.addWidget(item)


def command(label, *args):
    button(label, lambda: launch(*args))


def show_installer_log():
    state = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state")
    path = state / "femarch/calamares.log"
    try:
        with path.open("rb") as log:
            log.seek(max(0, path.stat().st_size - 512 * 1024))
            output = log.read().decode("utf-8", errors="replace")
    except OSError:
        QMessageBox.information(dialog, "Installer log", "Launch Calamares first to create a log.")
        return
    viewer = QDialog(dialog)
    viewer.setWindowTitle("Calamares installer log")
    viewer.resize(780, 500)
    contents = QPlainTextEdit(output)
    contents.setReadOnly(True)
    contents.verticalScrollBar().setValue(contents.verticalScrollBar().maximum())
    box = QVBoxLayout(viewer)
    box.addWidget(contents)

    def save_log():
        filename, _ = QFileDialog.getSaveFileName(
            viewer, "Save installer log", str(Path.home() / "calamares.log"),
            "Log files (*.log);;All files (*)")
        if filename:
            try:
                copyfile(path, filename)
            except OSError as error:
                QMessageBox.critical(viewer, "Unable to save installer log", str(error))

    save = QPushButton("Save full log...")
    save.clicked.connect(save_log)
    box.addWidget(save)
    viewer.exec()


def first_run():
    marker = HOME / "initialized"
    if marker.exists():
        return
    try:
        check_call(["plasma-apply-wallpaperimage", str(ASSETS / "midnight.png")])
        HOME.mkdir(parents=True, exist_ok=True)
        marker.touch()
        launch("femwelcome")
    except (OSError, SubprocessError) as error:
        print(f"FemArch desktop initialization: {error}", file=sys.stderr)


app = QApplication(sys.argv)
app.setDesktopFileName("org.femarch." + sys.argv[1])
app.setWindowIcon(QIcon.fromTheme("femarch"))
dialog = QDialog()
layout = QVBoxLayout(dialog)
mode = sys.argv[1]
if mode == "first-run":
    QTimer.singleShot(1500, lambda: (first_run(), app.quit()))
    sys.exit(app.exec())

dialog.setWindowTitle("FemArch " + {"settings": "Settings", "welcome": "Welcome",
                                    "picker": "Characters"}[mode])
dialog.setMinimumWidth(370)
if mode == "picker":
    search = QLineEdit(placeholderText="Search characters or names")
    items = QListWidget()
    status = QLabel("Double-click a character or press Enter to copy.")
    names = dict(zip(CHARS, ("smile happy laugh pink-heart purple-heart cat sparkles "
                              "moon game heart heart star star up down left right "
                              "arrows check bullet").split()))

    def refresh():
        query = search.text().casefold()
        items.clear()
        items.addItems([c for c in CHARS if query in (c + " " + names.get(c, "")).casefold()])
        items.setCurrentRow(0)

    def copy():
        item = items.currentItem()
        if item is not None:
            app.clipboard().setText(item.text())
            status.setText(f"Copied {item.text()}")

    search.textChanged.connect(refresh)
    search.returnPressed.connect(copy)
    items.itemActivated.connect(lambda _: copy())
    layout.addWidget(search)
    layout.addWidget(items)
    layout.addWidget(status)
    refresh()
    button("Copy", copy)
elif mode == "welcome":
    logo = QLabel()
    logo.setPixmap(QPixmap(str(ASSETS / "mascot.png")).scaled(
        180, 180, Qt.AspectRatioMode.KeepAspectRatio,
        Qt.TransformationMode.SmoothTransformation))
    layout.addWidget(logo, alignment=Qt.AlignmentFlag.AlignHCenter)
    if os.path.isfile("/run/femarch/live"):
        dialog.setMinimumWidth(425)
        dialog.setStyleSheet("""
            QDialog { background: #17171a; color: #eeeae5; }
            QLabel { color: #eeeae5; }
            QPushButton {
                background: #27272c; color: #eeeae5; border: 1px solid #515158;
                border-radius: 8px; padding: 8px 16px; min-height: 17px;
            }
            QPushButton:hover, QPushButton:focus { border-color: #e3dce3; }
            QPushButton:pressed { background: #34343a; }
            QPushButton#install { background: #eeeae5; color: #17171a; font-weight: 600; }
            QPushButton#install:hover, QPushButton#install:focus { border-color: #fbacd0; }
        """)
        layout.setContentsMargins(24, 16, 24, 24)
        layout.setSpacing(9)
        title = QLabel("FemArch Linux", alignment=Qt.AlignmentFlag.AlignCenter)
        title.setStyleSheet("font-size: 24px; font-weight: 600;")
        layout.addWidget(title)
        intro = QLabel("Explore the live desktop or install FemArch to a drive.",
                       alignment=Qt.AlignmentFlag.AlignCenter, wordWrap=True)
        layout.addWidget(intro)
        command("Install FemArch Linux", "feminstall")
        layout.itemAt(layout.count() - 1).widget().setObjectName("install")
        button("View installer log", show_installer_log)
    else:
        layout.addWidget(QLabel("FemArch Linux · Rolling release · KDE Plasma"))
        command("Update system", "kitty", "femupdate")
    command("Settings and themes", "femsettings")
    button("FemArch on GitHub", lambda: QDesktopServices.openUrl(QUrl(REPO)))
    button("ArchWiki", lambda: QDesktopServices.openUrl(QUrl("https://wiki.archlinux.org/")))
else:
    command("Appearance", "systemsettings", "kcm_colors")
    command("Wallpaper", "systemsettings", "kcm_wallpaper")
    command("Keyboard layouts", "systemsettings", "kcm_keyboard")
    command("Power and performance profiles", "systemsettings", "kcm_powerdevilprofilesconfig")
    command("System information", "kinfocenter")
    command("Storage usage", "filelight")
    command("Find apps in Discover", "plasma-discover")
    command("Update system", "kitty", "femupdate")
    command("Apply FemArch Midnight", "femtheme", "dark")
    command("Apply FemArch Pearl", "femtheme", "light")
    command("Apply UwU Stripes", "femtheme", "stripes")
    quiet = HOME / "quiet"

    def toggle_fetch():
        try:
            if quiet.exists():
                quiet.unlink()
            else:
                HOME.mkdir(parents=True, exist_ok=True)
                quiet.touch()
            fetch.setText(fetch_label())
        except OSError as error:
            QMessageBox.critical(dialog, "FemArch", str(error))

    def fetch_label():
        return ("Show" if quiet.exists() else "Hide") + " terminal system summary"

    button(fetch_label(), toggle_fetch)
    fetch = layout.itemAt(layout.count() - 1).widget()

dialog.show()
sys.exit(app.exec())
