shader_type spatial;
// Gouraud lighting: the PS1 calculated lighting per vertex.
render_mode vertex_lighting, cull_back, diffuse_lambert, specular_disabled, fog_disabled;
#include "res://addons/ps1_resurrect/shaders/ps1_surface.gdshaderinc"
