# Makefile for Dashboard DPI Shared Library
# ==============================================================================

# Directories
IMGUI_DIR = verilator_dpi_streaming/imgui
IMGUI_BACKEND_DIR = $(IMGUI_DIR)/backends

# Compiler settings
CXX ?= g++
CXXFLAGS = -std=c++17 -fPIC -Wall -O2
LDFLAGS = -shared
LIBS = -lglfw -lGL -lX11 -lpthread -ldl

# Build mode control
GRAPHICAL_DISP_ENABLE ?= 0

# Conditional compilation flags
ifeq ($(GRAPHICAL_DISP_ENABLE),1)
CXXFLAGS += -DENABLE_GRAPH_DISPLAY -DDISPLAY_MULTITHREADED
CXXFLAGS += -I$(IMGUI_DIR) -I$(IMGUI_BACKEND_DIR)

# ImGui source files (only when graphical display enabled)
IMGUI_SOURCES = $(IMGUI_DIR)/imgui.cpp \
                $(IMGUI_DIR)/imgui_draw.cpp \
                $(IMGUI_DIR)/imgui_tables.cpp \
                $(IMGUI_DIR)/imgui_widgets.cpp \
                $(IMGUI_BACKEND_DIR)/imgui_impl_glfw.cpp \
                $(IMGUI_BACKEND_DIR)/imgui_impl_opengl3.cpp

IMGUI_OBJECTS = $(IMGUI_SOURCES:.cpp=.o)
else
IMGUI_SOURCES =
IMGUI_OBJECTS =
endif

# Dashboard sources
DASHBOARD_SOURCES = dashboard_dpi.cpp
DASHBOARD_OBJECTS = $(DASHBOARD_SOURCES:.cpp=.o)

# Output library
SHARED_LIB = libdashboard.so
STATIC_LIB = libdashboard.a

# Targets
.PHONY: all shared static clean

all: shared

shared: $(SHARED_LIB)

static: $(STATIC_LIB)

$(SHARED_LIB): $(DASHBOARD_OBJECTS) $(IMGUI_OBJECTS)
	@echo "Building shared library: $@"
ifeq ($(GRAPHICAL_DISP_ENABLE),1)
	$(CXX) $(LDFLAGS) -o $@ $^ $(LIBS)
else
	$(CXX) $(LDFLAGS) -o $@ $^
endif
	@echo "Shared library built: $@"

$(STATIC_LIB): $(DASHBOARD_OBJECTS) $(IMGUI_OBJECTS)
	@echo "Building static library: $@"
	ar rcs $@ $^
	@echo "Static library built: $@"

# Compile dashboard_dpi.cpp
dashboard_dpi.o: dashboard_dpi.cpp dashboard_dpi.h
	@echo "Compiling $<"
	$(CXX) $(CXXFLAGS) -c $< -o $@

# Compile ImGui sources (only if GRAPHICAL_DISP_ENABLE=1)
ifeq ($(GRAPHICAL_DISP_ENABLE),1)
# Build ImGui objects first
$(IMGUI_OBJECTS): $(IMGUI_SOURCES)
	@echo "Compiling ImGui sources..."
	$(CXX) $(CXXFLAGS) -c $(IMGUI_DIR)/imgui.cpp -o $(IMGUI_DIR)/imgui.o
	$(CXX) $(CXXFLAGS) -c $(IMGUI_DIR)/imgui_draw.cpp -o $(IMGUI_DIR)/imgui_draw.o
	$(CXX) $(CXXFLAGS) -c $(IMGUI_DIR)/imgui_tables.cpp -o $(IMGUI_DIR)/imgui_tables.o
	$(CXX) $(CXXFLAGS) -c $(IMGUI_DIR)/imgui_widgets.cpp -o $(IMGUI_DIR)/imgui_widgets.o
	$(CXX) $(CXXFLAGS) -c $(IMGUI_BACKEND_DIR)/imgui_impl_glfw.cpp -o $(IMGUI_BACKEND_DIR)/imgui_impl_glfw.o
	$(CXX) $(CXXFLAGS) -c $(IMGUI_BACKEND_DIR)/imgui_impl_opengl3.cpp -o $(IMGUI_BACKEND_DIR)/imgui_impl_opengl3.o
endif

clean:
	@echo "Cleaning dashboard library build artifacts..."
	rm -f $(DASHBOARD_OBJECTS) $(IMGUI_OBJECTS) $(SHARED_LIB) $(STATIC_LIB)
	@echo "Clean complete."

help:
	@echo "Dashboard DPI Library Build"
	@echo "============================"
	@echo "Targets:"
	@echo "  make shared    - Build shared library (libdashboard.so) [default]"
	@echo "  make static    - Build static library (libdashboard.a)"
	@echo "  make clean     - Clean build artifacts"
	@echo ""
	@echo "Options:"
	@echo "  GRAPHICAL_DISP_ENABLE=1 - Enable graphical display (requires ImGui, GLFW, OpenGL)"
	@echo "  GRAPHICAL_DISP_ENABLE=0 - Disable graphical display (default, stub functions only)"
	@echo ""
	@echo "Examples:"
	@echo "  make                              - Build non-graphical shared library"
	@echo "  make GRAPHICAL_DISP_ENABLE=1      - Build graphical shared library"
	@echo "  make static GRAPHICAL_DISP_ENABLE=1 - Build graphical static library"
