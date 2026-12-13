class_name TutorialPageData
extends Resource

## Data container for a single page of the hanging tutorial notebook.

## Stable ID used by the field manual and tutorial progress.
@export var step_id: StringName

@export_group("Header")
## Main bold title displayed at the top of the upper page (e.g. "НАВЧАННЯ: КРОК 1").
@export var step_title: String = "НАВЧАННЯ: КРОК 1"
## Secondary subtitle below the main title.
@export var step_subtitle: String = "ЗАГЛУШКА КРОКУ"
## Short tag displayed in the lower-right corner of the upper page (e.g. "01. КУПА").
@export var section_tag: String = "01. РОЗДІЛ"

@export_group("Preview Media")
## Optional preview image or sprite frame for the upper preview box.
@export var preview_texture: Texture2D
## Optional looping gameplay clip for this page (prefer preview_video_path for lazy loading).
@export var preview_video: VideoStream
## Path to the looping gameplay clip, loaded on demand when the page is opened.
@export_file("*.ogv") var preview_video_path: String = ""
## Length used for the scrubber when the video format does not report a duration.
@export_range(0.1, 20.0, 0.1, "suffix:s") var preview_duration: float = 4.5
## Badge text in the top-right corner of the preview frame.
@export var media_badge: String = "ВІДЕО (GIF)"

@export_group("Instructions")
## Section heading at the top of the lined lower page.
@export var instructions_heading: String = "ІНСТРУКЦІЯ (ЗАГЛУШКА):"
## Numbered instruction lines (BBCode supported, e.g. [b][E][/b]).
@export_multiline var instructions_bbcode: String = "1. [b][КЛАВІША][/b] — Заглушка першого пункту.\n2. [b][ДІЯ][/b] — Заглушка другого пункту."
## Short tip text displayed on the taped sticky note (leave empty to hide the note).
@export_multiline var tip_text: String = "ПОРАДА: Текст підказки-заглушки."


## Returns the page's video stream, loading it on demand from preview_video_path.
func get_preview_video() -> VideoStream:
	if preview_video != null:
		return preview_video
	if not preview_video_path.is_empty() and ResourceLoader.exists(preview_video_path):
		return load(preview_video_path) as VideoStream
	return null
