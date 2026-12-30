shader_type canvas_item;
render_mode unshaded, skip_vertex_transform;

// 先完成衣袖、腿、身体和投影各自的局部变换，再沿世界竖直方向一起抬升。
// 保留角色本身的二维坐标，所以脚底排序和寻路检查用的仍是同一个格子。
uniform float lift;
void vertex() {
	VERTEX=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;
	VERTEX.y-=lift;
}
