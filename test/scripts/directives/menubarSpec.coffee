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

	it 'imports the LPN response returned by Normalize for a Petri net', inject ($controller, $rootScope, netStorageService) ->
		code = '.name "Probe"\n.type LPN\n\n.places\np0\n\n.transitions\nt1[label="t1"]\n\n.flows\nt1: {1*p0} -> {}\n\n.initial_marking {3*p0}'
		aptService.normalizeApt.and.returnValue({then: (callback) -> callback({data: {apt: code}})})
		formElements = [{}, {value: code.replace('LPN', 'PN')}, {value: true}]
		$rootScope.online = true
		$controller('menubarControllerController').importAPT()
		expect(netStorageService.getNetByName("Probe").type).toBe 'pn'

	it 'duplicates the open net once from File and opens the copy', inject ($compile, $rootScope, $state, netStorageService) ->
		scope = $rootScope.$new()
		scope.net = new TransitionSystem({name: 'Active TS'})
		netStorageService.addNet(scope.net)
		menu = $compile('<menubar></menubar>')(scope)
		$rootScope.$digest()
		file = menu[0].querySelector('md-menu-bar > md-menu')
		actions = file.querySelectorAll('button[ng-click*="duplicateNet"]')
		expect(actions.length).toBe 1
		actions[0]?.click()
		expect(netStorageService.getNetByName('Copy of Active TS').type).toBe 'lts'
		expect($state.go.calls.count()).toBe 1
		expect($state.go).toHaveBeenCalledWith('editor', {name: 'Copy of Active TS'})
		scope.$destroy()
		menu.remove()

	it 'adds node positions to the exported code when the option is ticked', inject ($controller, $rootScope, formDialogService) ->
		pn = new PetriNet({name: 'PN'})
		pn.addNode(new Place({label: 'p', x: 300, y: 250, fixed: true}))
		dialog = null
		formDialogService.runDialog = (options) -> dialog = options
		$controller('menubarControllerController').showAPT(pn)
		[checkbox] = dialog.formElements
		[output] = dialog.outputElements
		expect(checkbox.value).toBe false
		plainCode = output.value
		expect(plainCode).not.toContain 'x='

		link = null
		spyOn(HTMLAnchorElement.prototype, 'click').and.callFake -> link = this
		checkbox.value = true
		checkbox.onchange()
		expect(output.value).toContain 'p[x="300", y="250"]'
		expect(dialog.onComplete()).toBe false
		expect(decodeURIComponent(link.href)).toContain output.value

		checkbox.value = false
		checkbox.onchange()
		expect(output.value).toBe plainCode

	it 'restores the layout that Normalize drops from transition systems', inject ($controller, $rootScope, netStorageService) ->
		normalizedCode = '.name "layout"\n.type LTS\n.states\na[initial]\n.labels\n.arcs\n'
		aptService.normalizeApt.and.returnValue({then: (callback) -> callback({data: {apt: normalizedCode}})})
		formElements = [{}, {value: normalizedCode.replace('[initial]', '[initial, x="100", y="20"]')}, {value: true}]
		$rootScope.online = true
		$controller('menubarControllerController').importAPT()
		state = netStorageService.getNetByName('layout').getInitState()
		expect([state.x, state.y, state.fixed]).toEqual [100, 20, true]
