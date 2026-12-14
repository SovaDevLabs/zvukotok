QT += core network concurrent testlib
QT -= gui
CONFIG += console testcase c++14
CONFIG -= app_bundle
TARGET = tst_catalog
INCLUDEPATH += ../../src
SOURCES += tst_catalog.cpp ../../src/catalog.cpp
HEADERS += ../../src/catalog.h
