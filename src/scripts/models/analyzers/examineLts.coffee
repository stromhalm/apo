class @ExamineLts extends @Examination
	constructor: ->
		super()
		@name = "Transition System Analysis"
		@description = "Perform several tests on a transition system at once."

	examine: (apt, code) -> apt.examineLts(code)

	initialError: (currentNet) ->
		return "No initial state specified!" if not currentNet.getInitState()
		false
