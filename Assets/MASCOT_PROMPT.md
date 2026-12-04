# 原创角色生成记录

通过内置 image_gen 工具生成。输出为 1536 × 1024 PNG，包含透明通道。网格为三列两行，每格 512 × 512 像素，顺序从左到右、从上到下，对应疲惫度 0、20、40、60、80、100 分。

## 生成提示词

Use case: stylized-concept. Create a production-ready transparent-background sprite sheet for a native macOS desktop fatigue companion. Original character, not based on any existing franchise: an adorable small mint-and-cream cloud dumpling creature with two tiny leaflike ear tufts, plump cream round face, mint outer body, tiny rounded feet, short arms, warm coral blush, sophisticated soft 3D clay illustration, clean silhouette, no accessories, no glasses, no clothing, no props. Layout MUST be an exact evenly spaced 3 columns by 2 rows grid, six equal square cells, landscape canvas 1536x1024 preferred. Each cell contains the exact same character, identical centered position, identical size and body pose, complete silhouette inside its cell with comfortable padding, transparent background and no ground/shadow outside silhouette. Only the facial features change between cells, so the app can smoothly crossfade expressions. Reading order top left to bottom right: 1 happy energized with large sparkling open eyes and a clear upward smile, 2 relaxed smiling with large open eyes, 3 neutral and eyes moderately open, 4 tired with smaller half-lidded eyes and a mildly downturned mouth, 5 very tired with narrow drooping eyes and clear sad mouth, 6 exhausted with eyes nearly closed, sad mouth, relaxed drooping eyebrows. Clear visible differences in eyelids, eyebrows, and mouth corners. Character heads MUST remain rigidly aligned across all six cells. Render high-quality polished app mascot with crisp detailed edges, charming friendly proportions. Absolutely no text, labels, numbers, borders, watermarks, trademark characters, detectives, eyeglasses, or checkerboard pattern. True transparent alpha everywhere outside each silhouette.

## 运行时使用

main.m 按六格布局读取 PNG，不依赖旧的逐帧表情文件。相邻档位使用预乘透明度加法合成，分数变化以每秒最多一个完整范围逐步跟随。图标由 make-icon.m 读取第一格生成。
