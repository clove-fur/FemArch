import QtQuick 2.5
import calamares.slideshow 1.0

Presentation {
    id: presentation

    textColor: "#eeeeee"
    titleColor: "#f2d36b"
    fontFamily: "Noto Sans"

    Timer {
        interval: 7000
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: presentation.goToNextSlide()
    }

    Slide {
        title: qsTr("Welcome to FemArch Linux")
        centeredText: qsTr("A KDE Plasma desktop built on Arch Linux.")
    }

    Slide {
        title: qsTr("Make it yours")
        centeredText: qsTr("Choose your language, keyboard layout and time zone.")
    }

    Slide {
        title: qsTr("Before installing")
        centeredText: qsTr("Review the selected disk and partition layout carefully before confirming.")
    }

    function onActivate() {
        presentation.currentSlide = 0
    }

    function onLeave() {
    }
}
