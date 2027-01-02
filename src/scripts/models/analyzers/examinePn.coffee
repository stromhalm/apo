class @ExaminePn extends @Examination
	constructor: ->
		super()
		@name = "Petri Net Analysis"
		@description = "Perform several tests on a petri net at once."

	examine: (apt, code) -> apt.examinePn(code)
