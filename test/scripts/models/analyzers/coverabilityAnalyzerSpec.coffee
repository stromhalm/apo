describe 'CoverabilityAnalyzer', ->
	dialog = null
	formDialogService = null
	net = null

	beforeEach module 'app'

	beforeEach ->
		net = new PetriNet({name: "foo"})
		formDialogService =
			runDialog: (options) -> dialog = options
			close: jasmine.createSpy('close')
			scrollToBottom: ->

	# Runs the analyzer with a server that answers with the given function
	analyze = (answer) -> inject (converterService, netStorageService) ->
		apt = {getCoverabilityGraph: -> {then: answer}}
		new CoverabilityAnalyzer().run(apt, netStorageService, converterService, net, formDialogService, null, true)
		expect(dialog.onComplete([{value: "graph"}])).toBe false

	it 'adds the coverability graph and closes the dialog', ->
		analyze (success) -> success({data: {lts: '.name "x"\n.type LTS\n.states\ns0[initial]\n.labels\n.arcs\n'}})
		inject (netStorageService) -> expect(netStorageService.getNetByName("graph").type).toBe "lts"
		expect(formDialogService.close).toHaveBeenCalled()

	it 'shows errors of the server in the dialog', ->
		analyze (success) -> success({data: {error: "syntax error"}})
		expect(output.value for output in dialog.outputElements).toEqual ["syntax error"]
		expect(formDialogService.close).not.toHaveBeenCalled()

	it 'shows an error if the server is not reachable', ->
		analyze (success, error) -> error()
		expect(output.value for output in dialog.outputElements).toEqual ["Couldn't connect to server!"]

	it 'reports unreadable graphs and keeps the dialog open', ->
		analyze (success) -> success({data: {lts: 'invalid'}})
		expect(dialog.outputElements[0].name).toBe 'Error'
		expect(formDialogService.close).not.toHaveBeenCalled()
