/*
# Móvea — Seed catalog data

Populates the catalog with 4 instructors, 6 courses (each with 2-3 modules and several lessons),
and 2 packages that bundle courses. Uses fixed UUIDs for reproducibility on rebuilds.

Sample videos use Google's public gtv-videos-bucket, which is guaranteed to exist and serve.
Images use Pexels stock photos returned by the Pexels API.

## Data
- 4 instructors
- 6 courses (Ballet Inicial, Bachata Sensual, Contemporáneo, Heels Dance, Jazz Funk, Flexibilidad)
- 16 modules total
- ~40 lessons total (first lesson of featured courses is a free sample)
- 2 packages (Pack Iniciación, Pack Expresión)
*/

-- Instructors
INSERT INTO instructors (id, name, bio, avatar_url) VALUES
('00000000-0000-0000-0000-000000000001', 'Laura Vega', 'Bailarina y docente de ballet con más de 15 años de trayectoria. Formada en la Escuela Nacional de Danza, combina técnica clásica con una mirada consciente del cuerpo.', 'https://images.pexels.com/photos/6719010/pexels-photo-6719010.jpeg?auto=compress&cs=tinysrgb&h=400&w=400'),
('00000000-0000-0000-0000-000000000002', 'Mateo Ríos', 'Bailarín y coreógrafo de bachata sensual. Ha competido internacionalmente y enseña con un enfoque en conexión, ritmo y expresión.', 'https://images.pexels.com/photos/17718750/pexels-photo-17718750.jpeg?auto=compress&cs=tinysrgb&h=400&w=400'),
('00000000-0000-0000-0000-000000000003', 'Sofía Castro', 'Contemporánea y improvisación. Su trabajo explora la libertad de movimiento y la presencia escénica.', 'https://images.pexels.com/photos/3901636/pexels-photo-3901636.jpeg?auto=compress&cs=tinysrgb&h=400&w=400'),
('00000000-0000-0000-0000-000000000004', 'Daniela Morás', 'Especialista en heels dance y jazz funk. Con energía y actitud, guía a sus alumnas a encontrar seguridad sobre el taco.', 'https://images.pexels.com/photos/8957631/pexels-photo-8957631.jpeg?auto=compress&cs=tinysrgb&h=400&w=400')
ON CONFLICT (id) DO NOTHING;

-- Courses
INSERT INTO courses (id, title, description, style, level, price_cents, image_url, sample_video_url, instructor_id, duration_text, is_featured, sort_order) VALUES
('00000000-0000-0000-0000-000000000011', 'Ballet Inicial', 'Un recorrido desde los fundamentos del ballet: postura, posición de brazos, trabajo en la barra y musicalidad. Pensado para quienes se acercan al ballet por primera vez, sin exigencias y con acompañamiento cercano.', 'Ballet', 'Para empezar', 1900, 'https://images.pexels.com/photos/8463037/pexels-photo-8463037.jpeg?auto=compress&cs=tinysrgb&h=650&w=940', 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyrides.mp4', '00000000-0000-0000-0000-000000000001', '8 semanas', true, 1),
('00000000-0000-0000-0000-000000000012', 'Bachata Sensual', 'Descubre la bachata desde la conexión y el ritmo. Aprende figuras, body waves y la expresión que hace única a la bachata sensual.', 'Bachata', 'Nivel abierto', 1900, 'https://images.pexels.com/photos/8281157/pexels-photo-8281157.jpeg?auto=compress&cs=tinysrgb&h=650&w=940', 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4', '00000000-0000-0000-0000-000000000002', '6 semanas', true, 2),
('00000000-0000-0000-0000-000000000013', 'Contemporáneo', 'Explora el movimiento contemporáneo desde la libertad y la presencia. Suelo, improvisación guiada y secuencias que invitan a habitar el cuerpo.', 'Contemporáneo', 'Intermedio', 2400, 'https://images.pexels.com/photos/6926734/pexels-photo-6926734.jpeg?auto=compress&cs=tinysrgb&h=650&w=940', 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4', '00000000-0000-0000-0000-000000000003', '10 semanas', true, 3),
('00000000-0000-0000-0000-000000000014', 'Heels Dance', 'Seguridad, actitud y coreografía sobre taco. Un curso para soltar el cuerpo, ganar confianza y aprender rutinas con carácter.', 'Heels', 'Nivel abierto', 1900, 'https://images.pexels.com/photos/14100693/pexels-photo-14100693.jpeg?auto=compress&cs=tinysrgb&h=650&w=940', 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerFun.mp4', '00000000-0000-0000-0000-000000000004', '5 semanas', false, 4),
('00000000-0000-0000-0000-000000000015', 'Jazz Funk', 'Energía, musicalidad y flow. Coreografías dinámicas que mezclar jazz y funk para que encuentres tu estilo sobre el escenario.', 'Jazz Funk', 'Intermedio', 2200, 'https://images.pexels.com/photos/6926046/pexels-photo-6926046.jpeg?auto=compress&cs=tinysrgb&h=650&w=940', 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerMeltdowns.mp4', '00000000-0000-0000-0000-000000000004', '7 semanas', false, 5),
('00000000-0000-0000-0000-000000000016', 'Flexibilidad y Movilidad', 'Gana movilidad, control y bienestar. Sesiones progresivas para soltar tensión, mejorar tu rango de movimiento y cuidar tu cuerpo.', 'Flexibilidad', 'Todos los niveles', 1500, 'https://images.pexels.com/photos/3764396/pexels-photo-3764396.jpeg?auto=compress&cs=tinysrgb&h=650&w=940', 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyrides.mp4', '00000000-0000-0000-0000-000000000001', '4 semanas', false, 6)
ON CONFLICT (id) DO NOTHING;

-- Modules for Ballet Inicial (c11)
INSERT INTO modules (id, course_id, title, sort_order) VALUES
('00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000011', 'Fundamentos y postura', 1),
('00000000-0000-0000-0000-000000000102', '00000000-0000-0000-0000-000000000011', 'Trabajo en la barra', 2),
('00000000-0000-0000-0000-000000000103', '00000000-0000-0000-0000-000000000011', 'Centro y musicalidad', 3)
ON CONFLICT (id) DO NOTHING;

-- Modules for Bachata Sensual (c12)
INSERT INTO modules (id, course_id, title, sort_order) VALUES
('00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000012', 'Pasos básicos y ritmo', 1),
('00000000-0000-0000-0000-000000000202', '00000000-0000-0000-0000-000000000012', 'Body waves y conexión', 2),
('00000000-0000-0000-0000-000000000203', '00000000-0000-0000-0000-000000000012', 'Figuras y coreografía', 3)
ON CONFLICT (id) DO NOTHING;

-- Modules for Contemporáneo (c13)
INSERT INTO modules (id, course_id, title, sort_order) VALUES
('00000000-0000-0000-0000-000000000301', '00000000-0000-0000-0000-000000000013', 'Suelo y respiración', 1),
('00000000-0000-0000-0000-000000000302', '00000000-0000-0000-0000-000000000013', 'Improvisación guiada', 2),
('00000000-0000-0000-0000-000000000303', '00000000-0000-0000-0000-000000000013', 'Secuencia y presencia', 3)
ON CONFLICT (id) DO NOTHING;

-- Modules for Heels Dance (c14)
INSERT INTO modules (id, course_id, title, sort_order) VALUES
('00000000-0000-0000-0000-000000000401', '00000000-0000-0000-0000-000000000014', 'Seguridad sobre el taco', 1),
('00000000-0000-0000-0000-000000000402', '00000000-0000-0000-0000-000000000014', 'Coreografía con actitud', 2)
ON CONFLICT (id) DO NOTHING;

-- Modules for Jazz Funk (c15)
INSERT INTO modules (id, course_id, title, sort_order) VALUES
('00000000-0000-0000-0000-000000000501', '00000000-0000-0000-0000-000000000015', 'Calentamiento y estilo', 1),
('00000000-0000-0000-0000-000000000502', '00000000-0000-0000-0000-000000000015', 'Coreografía funk', 2),
('00000000-0000-0000-0000-000000000503', '00000000-0000-0000-0000-000000000015', 'Montaje final', 3)
ON CONFLICT (id) DO NOTHING;

-- Modules for Flexibilidad (c16)
INSERT INTO modules (id, course_id, title, sort_order) VALUES
('00000000-0000-0000-0000-000000000601', '00000000-0000-0000-0000-000000000016', 'Movilidad articular', 1),
('00000000-0000-0000-0000-000000000602', '00000000-0000-0000-0000-000000000016', 'Estiramientos profundos', 2)
ON CONFLICT (id) DO NOTHING;

-- Lessons for Ballet Inicial
INSERT INTO lessons (id, module_id, title, duration_seconds, video_url, is_free_sample, sort_order) VALUES
('00000000-0000-0000-0000-000000001101', '00000000-0000-0000-0000-000000000101', 'Bienvenida al curso', 180, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyrides.mp4', true, 1),
('00000000-0000-0000-0000-000000001102', '00000000-0000-0000-0000-000000000101', 'Postura básica del ballet', 420, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4', false, 2),
('00000000-0000-0000-0000-000000001103', '00000000-0000-0000-0000-000000000101', 'Posiciones de brazos', 360, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4', false, 3),
('00000000-0000-0000-0000-000000001104', '00000000-0000-0000-0000-000000000102', 'Pliés y tendus en la barra', 480, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerFun.mp4', false, 1),
('00000000-0000-0000-0000-000000001105', '00000000-0000-0000-0000-000000000102', 'Développé y grand battement', 420, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerMeltdowns.mp4', false, 2),
('00000000-0000-0000-0000-000000001106', '00000000-0000-0000-0000-000000000103', 'Centro: port de bras', 360, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyrides.mp4', false, 1),
('00000000-0000-0000-0000-000000001107', '00000000-0000-0000-0000-000000000103', 'Saltos pequeños y musicalidad', 390, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4', false, 2)
ON CONFLICT (id) DO NOTHING;

-- Lessons for Bachata Sensual
INSERT INTO lessons (id, module_id, title, duration_seconds, video_url, is_free_sample, sort_order) VALUES
('00000000-0000-0000-0000-000000001201', '00000000-0000-0000-0000-000000000201', 'Introducción a la bachata', 200, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4', true, 1),
('00000000-0000-0000-0000-000000001202', '00000000-0000-0000-0000-000000000201', 'Paso básico lateral', 300, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4', false, 2),
('00000000-0000-0000-0000-000000001203', '00000000-0000-0000-0000-000000000201', 'Conteo y musicalidad', 240, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerFun.mp4', false, 3),
('00000000-0000-0000-0000-000000001204', '00000000-0000-0000-0000-000000000202', 'Body wave frontal', 360, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerMeltdowns.mp4', false, 1),
('00000000-0000-0000-0000-000000001205', '00000000-0000-0000-0000-000000000202', 'Conexión de pareja', 420, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyrides.mp4', false, 2),
('00000000-0000-0000-0000-000000001206', '00000000-0000-0000-0000-000000000203', 'Figura: el columpio', 390, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4', false, 1),
('00000000-0000-0000-0000-000000001207', '00000000-0000-0000-0000-000000000203', 'Coreografía final', 480, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4', false, 2)
ON CONFLICT (id) DO NOTHING;

-- Lessons for Contemporáneo
INSERT INTO lessons (id, module_id, title, duration_seconds, video_url, is_free_sample, sort_order) VALUES
('00000000-0000-0000-0000-000000001301', '00000000-0000-0000-0000-000000000301', 'Conoce el contemporáneo', 210, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4', true, 1),
('00000000-0000-0000-0000-000000001302', '00000000-0000-0000-0000-000000000301', 'Trabajo de suelo: rodar y fluir', 450, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerFun.mp4', false, 2),
('00000000-0000-0000-0000-000000001303', '00000000-0000-0000-0000-000000000301', 'Respiración y peso', 360, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerMeltdowns.mp4', false, 3),
('00000000-0000-0000-0000-000000001304', '00000000-0000-0000-0000-000000000302', 'Improvisación guiada I', 420, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyrides.mp4', false, 1),
('00000000-0000-0000-0000-000000001305', '00000000-0000-0000-0000-000000000302', 'Improvisación guiada II', 420, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4', false, 2),
('00000000-0000-0000-0000-000000001306', '00000000-0000-0000-0000-000000000303', 'Secuencia de movimiento', 480, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4', false, 1),
('00000000-0000-0000-0000-000000001307', '00000000-0000-0000-0000-000000000303', 'Presencia escénica', 360, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerFun.mp4', false, 2)
ON CONFLICT (id) DO NOTHING;

-- Lessons for Heels Dance
INSERT INTO lessons (id, module_id, title, duration_seconds, video_url, is_free_sample, sort_order) VALUES
('00000000-0000-0000-0000-000000001401', '00000000-0000-0000-0000-000000000401', 'Primeros pasos en taco', 240, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerFun.mp4', true, 1),
('00000000-0000-0000-0000-000000001402', '00000000-0000-0000-0000-000000000401', 'Caminata con actitud', 360, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerMeltdowns.mp4', false, 2),
('00000000-0000-0000-0000-000000001403', '00000000-0000-0000-0000-000000000401', 'Equilibrio y poses', 300, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyrides.mp4', false, 3),
('00000000-0000-0000-0000-000000001404', '00000000-0000-0000-0000-000000000402', 'Coreografía: primer bloque', 420, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4', false, 1),
('00000000-0000-0000-0000-000000001405', '00000000-0000-0000-0000-000000000402', 'Coreografía: montaje completo', 480, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4', false, 2)
ON CONFLICT (id) DO NOTHING;

-- Lessons for Jazz Funk
INSERT INTO lessons (id, module_id, title, duration_seconds, video_url, is_free_sample, sort_order) VALUES
('00000000-0000-0000-0000-000000001501', '00000000-0000-0000-0000-000000000501', 'Calentamiento dinámico', 300, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerMeltdowns.mp4', false, 1),
('00000000-0000-0000-0000-000000001502', '00000000-0000-0000-0000-000000000501', 'Estilo y actitud funk', 360, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyrides.mp4', false, 2),
('00000000-0000-0000-0000-000000001503', '00000000-0000-0000-0000-000000000502', 'Coreografía: bloque A', 420, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4', false, 1),
('00000000-0000-0000-0000-000000001504', '00000000-0000-0000-0000-000000000502', 'Coreografía: bloque B', 420, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4', false, 2),
('00000000-0000-0000-0000-000000001505', '00000000-0000-0000-0000-000000000503', 'Montaje final completo', 540, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerFun.mp4', false, 1)
ON CONFLICT (id) DO NOTHING;

-- Lessons for Flexibilidad
INSERT INTO lessons (id, module_id, title, duration_seconds, video_url, is_free_sample, sort_order) VALUES
('00000000-0000-0000-0000-000000001601', '00000000-0000-0000-0000-000000000601', 'Movilidad de cadera', 300, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyrides.mp4', true, 1),
('00000000-0000-0000-0000-000000001602', '00000000-0000-0000-0000-000000000601', 'Movilidad de columna', 360, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4', false, 2),
('00000000-0000-0000-0000-000000001603', '00000000-0000-0000-0000-000000000602', 'Estiramientos de piernas', 420, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4', false, 1),
('00000000-0000-0000-0000-000000001604', '00000000-0000-0000-0000-000000000602', 'Relajación y bienestar', 300, 'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerFun.mp4', false, 2)
ON CONFLICT (id) DO NOTHING;

-- Packages
INSERT INTO packages (id, title, description, price_cents, image_url) VALUES
('00000000-0000-0000-0000-000000000021', 'Pack Iniciación', 'Empieza a moverte con los fundamentos del ballet y la flexibilidad. Dos cursos para construir tu base.', 2900, 'https://images.pexels.com/photos/13423797/pexels-photo-13423797.jpeg?auto=compress&cs=tinysrgb&h=650&w=940'),
('00000000-0000-0000-0000-000000000022', 'Pack Expresión', 'Contemporáneo, Heels y Jazz Funk: tres cursos para explorar tu expresión y tu actitud sobre el escenario.', 5200, 'https://images.pexels.com/photos/10273380/pexels-photo-10273380.jpeg?auto=compress&cs=tinysrgb&h=650&w=940')
ON CONFLICT (id) DO NOTHING;

-- Package <-> Course links
INSERT INTO package_courses (package_id, course_id) VALUES
('00000000-0000-0000-0000-000000000021', '00000000-0000-0000-0000-000000000011'),
('00000000-0000-0000-0000-000000000021', '00000000-0000-0000-0000-000000000016'),
('00000000-0000-0000-0000-000000000022', '00000000-0000-0000-0000-000000000013'),
('00000000-0000-0000-0000-000000000022', '00000000-0000-0000-0000-000000000014'),
('00000000-0000-0000-0000-000000000022', '00000000-0000-0000-0000-000000000015')
ON CONFLICT DO NOTHING;
