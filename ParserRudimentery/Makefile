# ==============================================================================
# Makefile for ParserRudimentery
# ==============================================================================
# Builds the XML parser tool that generates co-simulation SystemVerilog files
# from Verilator XML output.
# ==============================================================================

# Compiler
CXX = g++

# Compiler flags
CXXFLAGS = -I. -I../pugixml-1.14/src -std=c++17 -Wall -Wextra

# Source files
SRCS = parser.cpp
PUGIXML_SRC = ../pugixml-1.14/src/pugixml.cpp

# Object files
OBJS = parser.o pugixml.o

# Executable name
TARGET = parser

.PHONY: all clean

all: $(TARGET)

$(TARGET): $(OBJS)
	$(CXX) $(CXXFLAGS) -o $(TARGET) $(OBJS)

parser.o: parser.cpp
	$(CXX) $(CXXFLAGS) -c parser.cpp -o parser.o

pugixml.o: $(PUGIXML_SRC)
	$(CXX) $(CXXFLAGS) -c $(PUGIXML_SRC) -o pugixml.o

clean:
	rm -f $(OBJS) $(TARGET)
