# Makefile for the display testbench
CXX = g++
CXXFLAGS = -Wall -Wextra -std=c++17 -O2 -g -DDISPLAY_MULTITHREADED


# ImGui, GLFW, and OpenGL include paths
IMGUI_DIR = ../imgui
IMGUI_BACKENDS_DIR = $(IMGUI_DIR)/backends
GLFW_INCLUDE_DIR = /usr/include # Assuming GLFW is installed system-wide or symlinked

INCLUDE_PATHS = -I$(IMGUI_DIR) -I$(IMGUI_BACKENDS_DIR) -I$(GLFW_INCLUDE_DIR) -I..

# ImGui, GLFW, and OpenGL library paths and libraries
# Adjust these paths and libraries based on your system and installation
GLFW_LIB_PATH = /usr/lib
OPENGL_LIB_PATH = /usr/lib

LIBS = -L$(GLFW_LIB_PATH) -lglfw -L$(OPENGL_LIB_PATH) -lGL -lX11 -pthread -ldl

# Source files
IMGUI_SOURCES = \
	$(IMGUI_DIR)/imgui.cpp \
	$(IMGUI_DIR)/imgui_draw.cpp \
	$(IMGUI_DIR)/imgui_tables.cpp \
	$(IMGUI_DIR)/imgui_widgets.cpp

IMGUI_BACKEND_SOURCES = \
	$(IMGUI_BACKENDS_DIR)/imgui_impl_glfw.cpp \
	$(IMGUI_BACKENDS_DIR)/imgui_impl_opengl3.cpp

TESTBENCH_SOURCE = main.cpp

# Object files
IMGUI_OBJECTS = $(patsubst %.cpp, %.o, $(IMGUI_SOURCES))
IMGUI_BACKEND_OBJECTS = $(patsubst %.cpp, %.o, $(IMGUI_BACKEND_SOURCES))
TESTBENCH_OBJECT = $(patsubst %.cpp, %.o, $(TESTBENCH_SOURCE))

# Executable names
TARGET = test_display
TARGET_EXPANSION = test_expansion

# Default target
all: $(TARGET)

# Build expansion test
expansion: $(TARGET_EXPANSION)

# Link the main test executable
$(TARGET): $(IMGUI_OBJECTS) $(IMGUI_BACKEND_OBJECTS) $(TESTBENCH_OBJECT)
	$(CXX) $(CXXFLAGS) $^ $(LIBS) -o $@

# Link the expansion test executable
$(TARGET_EXPANSION): $(IMGUI_OBJECTS) $(IMGUI_BACKEND_OBJECTS) test_expansion.o
	$(CXX) $(CXXFLAGS) $^ $(LIBS) -o $@

# Compile ImGui sources
$(IMGUI_DIR)/%.o: $(IMGUI_DIR)/%.cpp
	$(CXX) $(CXXFLAGS) $(INCLUDE_PATHS) -c $< -o $@

# Compile ImGui backend sources
$(IMGUI_BACKENDS_DIR)/%.o: $(IMGUI_BACKENDS_DIR)/%.cpp
	$(CXX) $(CXXFLAGS) $(INCLUDE_PATHS) -c $< -o $@

# Compile testbench source
%.o: %.cpp
	$(CXX) $(CXXFLAGS) $(INCLUDE_PATHS) -c $< -o $@

# Run target
run: $(TARGET)
	./$(TARGET)

# Clean target
clean:
	rm -f $(IMGUI_OBJECTS) $(IMGUI_BACKEND_OBJECTS) $(TESTBENCH_OBJECT) test_expansion.o $(TARGET) $(TARGET_EXPANSION)

.PHONY: help
help:
	@echo "Makefile targets:"
	@echo "  all       - Builds the $(TARGET) executable (default)."
	@echo "  expansion - Builds the $(TARGET_EXPANSION) test to verify address range expansion."
	@echo "  run       - Builds and runs the $(TARGET) executable."
	@echo "  clean     - Removes all compiled object files and executables."
	@echo "  help      - Displays this help message."
