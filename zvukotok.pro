TEMPLATE = app
TARGET = zvukotok
QT += quick network concurrent
CONFIG += c++17
SOURCES += src/main.cpp src/catalog.cpp src/localsongs.cpp src/icons.cpp
HEADERS += src/catalog.h src/localsongs.h src/icons.h
