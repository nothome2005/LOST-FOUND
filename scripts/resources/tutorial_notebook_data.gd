class_name TutorialNotebookData
extends Resource

## Ordered collection of pages displayed inside the hanging tutorial notebook.

@export_group("Cover")
## Title printed on the closed front cover before the notebook unfolds.
@export var cover_title: String = "ІНСТРУКТАЖ"
## Subtitle printed on the closed front cover.
@export var cover_subtitle: String = "ПОСІБНИК ПРАЦІВНИКА"

@export_group("Pages")
## Ordered list of tutorial pages navigated with A / D.
@export var pages: Array[TutorialPageData] = []

@export_group("Controls")
## Text displayed on the confirm button below the notebook.
@export var confirm_label: String = "[ ENTER ] ЗРОЗУМІЛО"
