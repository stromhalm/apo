describe 'menubar controller', ->
	aptService = null
	formElements = null

	beforeEach module 'app'

	beforeEach module ($provide, $urlRouterProvider) ->
		$urlRouterProvider.deferIntercept()
		aptService = {normalizeApt: jasmine.createSpy('normalizeApt')}
		$provide.value 'aptService', aptService
		$provide.value 'formDialogService', {runDialog: -> {then: (callback) -> callback(formElements)}}
		$provide.value '$state', {go: jasmine.createSpy('go')}
		return

	it 'normalizes APT code before importing it', inject ($controller, $rootScope, netStorageService) ->
		normalizedCode = '.name "imported"\n.type LTS\n.states\na[initial]\n.labels\n.arcs\n'
		aptService.normalizeApt.and.returnValue({then: (callback) -> callback({data: {apt: normalizedCode}})})
		formElements = [{}, {value: "original code"}, {value: true}]
		$rootScope.online = true

		$controller('menubarControllerController').importAPT()

		expect(aptService.normalizeApt).toHaveBeenCalledWith("original code")
		expect(netStorageService.getNetByName("imported").type).toBe "lts"

	it 'warns before exporting or analyzing an unlabelled direction', inject ($controller, formDialogService, $rootScope) ->
		ts = new TransitionSystem({name: 'TS'})
		a = ts.addState({label: 'a'})
		b = ts.addState({label: 'b'})
		ts.setInitState(a)
		edge = ts.addEdge(new TsEdge({source: a, target: b, right: 1, left: 1, labelsRight: ['x']}))
		$rootScope.online = true
		dialog = null
		formDialogService.runDialog = (options) -> dialog = options
		menu = $controller('menubarControllerController')
		menu.showAPT(ts)
		expect(dialog.staticError(ts)).toContain 'b → a'
		expect(dialog.onComplete).toBeUndefined()
		for analyzer in ts.analyzers
			menu.startAnalyzer(analyzer, ts)
			expect(dialog.staticError(ts)).toContain 'b → a'
		edge.labelsLeft.push 'y'
		menu.showAPT(ts)
		expect(dialog.outputElements[0].value).toContain 'b y a'
