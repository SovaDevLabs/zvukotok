QT += core testlib concurrent
QT -= gui
CONFIG += console testcase c++17
TARGET = tst_files
INCLUDEPATH += ../../src
SOURCES += tst_files.cpp ../../src/localsongs.cpp
HEADERS += ../../src/localsongs.h
