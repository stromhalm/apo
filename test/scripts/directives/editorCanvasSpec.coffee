describe 'editorCanvas directive', ->
	activeTool = null
	element = null
	mockNet = null
	originalCancelAnimationFrame = null
	originalRequestAnimationFrame = null
	scope = null
	svgElement = null

	buildSimulation = ->
		simulation = {}
		simulation.nodes = jasmine.createSpy('nodes').and.returnValue(simulation)
		simulation.links = jasmine.createSpy('links').and.returnValue(simulation)
		simulation.linkDistance = jasmine.createSpy('linkDistance').and.returnValue(simulation)
		simulation.linkStrength = jasmine.createSpy('linkStrength').and.returnValue(simulation)
		simulation.friction = jasmine.createSpy('friction').and.returnValue(simulation)
		simulation.charge = jasmine.createSpy('charge').and.returnValue(simulation)
		simulation.gravity = jasmine.createSpy('gravity').and.returnValue(simulation)
		simulation.on = jasmine.createSpy('on').and.returnValue(simulation)
		simulation.start = jasmine.createSpy('start').and.returnValue(simulation)
		simulation.stop = jasmine.createSpy('stop').and.returnValue(simulation)
		simulation.size = jasmine.createSpy('size').and.returnValue(simulation)
		simulation.resume = jasmine.createSpy('resume').and.returnValue(simulation)
		simulation

	buildTool = ->
		name: 'Places'
		draggable: false
		clickOnCanvas: jasmine.createSpy('clickOnCanvas')
		dblClickOnCanvas: jasmine.createSpy('dblClickOnCanvas')
		mouseDownOnCanvas: jasmine.createSpy('mouseDownOnCanvas')
		mouseUpOnCanvas: jasmine.createSpy('mouseUpOnCanvas')
		clickOnNode: jasmine.createSpy('clickOnNode')
		dblClickOnNode: jasmine.createSpy('dblClickOnNode')
		mouseDownOnNode: jasmine.createSpy('mouseDownOnNode')
		mouseUpOnNode: jasmine.createSpy('mouseUpOnNode')
		clickOnEdge: jasmine.createSpy('clickOnEdge')
		dblClickOnEdge: jasmine.createSpy('dblClickOnEdge')
		mouseDownOnEdge: jasmine.createSpy('mouseDownOnEdge')
		mouseUpOnEdge: jasmine.createSpy('mouseUpOnEdge')

	beforeEach module 'app'

	beforeEach module ($provide, $urlRouterProvider) ->
		# Keep the router from loading the editor page
		$urlRouterProvider.deferIntercept()

		activeTool = buildTool()
		mockNet =
			name: 'Spec Net'
			nodes: []
			edges: []
			tools: [activeTool]
			getActiveTool: -> activeTool
			isConnectable: -> false

		$provide.value 'netStorageService',
			nets: [mockNet]
			getNetByName: -> mockNet
			deleteNet: jasmine.createSpy('deleteNet')
		$provide.value '$state',
			go: jasmine.createSpy('go')
		$provide.value '$stateParams',
			name: mockNet.name
		$provide.value 'converterService', {}
		$provide.value 'formDialogService', {}
		return

	beforeEach inject ($compile, $rootScope, $timeout) ->
		animationTimestamp = 0
		originalRequestAnimationFrame = window.requestAnimationFrame
		originalCancelAnimationFrame = window.cancelAnimationFrame
		window.requestAnimationFrame = (callback) ->
			animationTimestamp += 90
			callback(animationTimestamp)
			animationTimestamp
		window.cancelAnimationFrame = ->

		spyOn(d3.layout, 'force').and.callFake(buildSimulation)

		element = angular.element('<editor-canvas></editor-canvas>')
		angular.element(document.body).append(element)
		$compile(element)($rootScope.$new())
		$rootScope.$digest()

		scope = element.scope()
		svgElement = element[0].querySelector('svg')
		svgElement.getBoundingClientRect = ->
			left: 100
			top: 50
			width: 800
			height: 600

		$timeout.flush()

	afterEach ->
		scope.$destroy() unless scope.$$destroyed
		window.requestAnimationFrame = originalRequestAnimationFrame
		window.cancelAnimationFrame = originalCancelAnimationFrame
		element.remove() if element

	it 'centers the full drawing including labels without moving nodes', ->
		mockNet.nodes.push(new Place({x: -200, y: 100, label: 'a long place name'}))
		mockNet.nodes.push(new Place({x: 1200, y: 400}))
		scope.viewport.panBy(500, 300)
		scope.$digest()
		box = svgElement.querySelector('.viewport').getBBox()
		element[0].querySelector('[aria-label="Zoom to fit"]').click()
		expect(scope.viewport.translateX + (box.x + box.width / 2) * scope.viewport.scale).toBeCloseTo 400
		expect(scope.viewport.translateY + (box.y + box.height / 2) * scope.viewport.scale).toBeCloseTo 300
		expect(box.width * scope.viewport.scale).toBeLessThan 800
		expect(mockNet.nodes[0].x).toBe -200

	it 'exports a standalone Petri net with labels, tokens and both arrow heads', inject (svgExportService) ->
		pn = new PetriNet({name: 'A & B'})
		p = pn.addNode(new Place({label: 'P<&>', tokens: 4, x: -250, y: 40}))
		t = pn.addNode(new Transition({label: 'T', x: 350, y: 40}))
		pn.addEdge(new PnEdge({source: p, target: t, left: 2, right: 3}))
		scope.net = pn
		scope.viewport.panBy(1500, 900)
		scope.viewport.scale = 3
		scope.$digest()

		xml = svgExportService.serialize(pn.name, svgElement)
		doc = new DOMParser().parseFromString(xml, 'image/svg+xml')
		expect(doc.documentElement.localName).toBe 'svg'
		expect(doc.querySelector('title').textContent).toBe pn.name
		expect(doc.querySelector('rect').getAttribute('x')).toBe '-18'
		expect(doc.documentElement.textContent).toContain 'P<&>'
		expect(doc.documentElement.textContent).toContain '4'
		expect(doc.querySelector('textPath').textContent).toContain '2 | 3'
		expect(doc.querySelector('marker#endArrow').getAttribute('viewBox')).toBe '0 -5 10 10'
		expect(doc.querySelector('path[marker-start]').getAttribute('marker-end')).toBe 'url(#endArrow)'
		expect(doc.documentElement.viewBox.baseVal.width).toBeGreaterThan 630
		expect(xml).not.toContain 'translate(1500'
		expect(xml).not.toContain 'ng-click'
		expect(xml).not.toContain 'dragline'
		expect(svgElement.querySelector('.viewport').getAttribute('transform')).toContain 'translate(1500'

	it 'preserves self-loop labels, their local references and the initial arrow', inject (svgExportService) ->
		ts = new TransitionSystem({name: 'LTS'})
		a = ts.addState({x: 100, y: 80, label: 'start', labelsToSelf: ['go']})
		ts.setInitState(a)
		scope.net = ts
		scope.$digest()
		xml = svgExportService.serialize(ts.name, svgElement)
		doc = new DOMParser().parseFromString(xml, 'image/svg+xml')
		expect(doc.querySelectorAll('circle').length).toBe 1
		expect(doc.querySelectorAll('path[marker-end]').length).toBe 2
		for label in doc.querySelectorAll('textPath')
			ref = label.getAttributeNS('http://www.w3.org/1999/xlink', 'href')
			expect(ref.charAt(0)).toBe '#'
			expect(doc.getElementById(ref.slice(1))).not.toBeNull()
		expect(doc.documentElement.textContent).toContain 'go'

	it 'downloads a named SVG and releases the temporary URL', inject ($controller, $timeout) ->
		mockNet.nodes.push(new Place({x: 40, y: 80, label: 'a'}))
		scope.$digest()
		spyOn(URL, 'createObjectURL').and.returnValue('blob:mock')
		spyOn(URL, 'revokeObjectURL')
		spyOn(HTMLAnchorElement.prototype, 'click').and.callFake ->
			expect(@download).toBe 'Spec Net.svg'
			expect(@href).toBe 'blob:mock'
		$controller('menubarControllerController').exportSVG(mockNet)
		expect(HTMLAnchorElement.prototype.click).toHaveBeenCalled()
		expect(URL.createObjectURL.calls.mostRecent().args[0].type).toContain 'image/svg+xml'
		expect(document.querySelector('a[download="Spec Net.svg"]')).toBeNull()
		$timeout.flush()
		expect(URL.revokeObjectURL).toHaveBeenCalledWith('blob:mock')

	it 'changes the scale when using the zoom controls', ->
		event =
			preventDefault: ->
			stopPropagation: ->

		expect(scope.viewport.scale).toBe 1

		scope.zoomIn(event)
		expect(scope.viewport.scale).toBeCloseTo 1.2, 5

		scope.zoomOut(event)
		expect(scope.viewport.scale).toBeCloseTo 1, 5

	it 'pans the viewport when dragging the empty canvas', ->
		scope.mouseDownOnCanvas({
			target: svgElement
			clientX: 110
			clientY: 70
		})
		scope.mouseMoveOnCanvas({
			clientX: 150
			clientY: 120
		})
		scope.mouseUpOnCanvas({})

		expect(scope.viewport.translateX).toBe 40
		expect(scope.viewport.translateY).toBe 50
		expect(activeTool.mouseDownOnCanvas).not.toHaveBeenCalled()

	it 'translates canvas clicks through the viewport transform', ->
		scope.viewport.scale = 2
		scope.viewport.translateX = 50
		scope.viewport.translateY = 30

		scope.clickOnCanvas({
			target: svgElement
			clientX: 170
			clientY: 130
		})

		clickArgs = activeTool.clickOnCanvas.calls.mostRecent().args
		clickPoint = clickArgs[1]
		expect(clickPoint.x).toBeCloseTo 10, 5
		expect(clickPoint.y).toBeCloseTo 25, 5

	it 'does not start panning while a node drag is active', ->
		node = new Place({id: 1, x: 20, y: 30})
		nodeEvent =
			preventDefault: ->
			stopPropagation: ->

		scope.mouseDownOnNode(node, nodeEvent)
		scope.mouseMoveOnCanvas({
			target: svgElement
			clientX: 180
			clientY: 140
		})

		expect(scope.viewport.translateX).toBe 0
		expect(scope.viewport.translateY).toBe 0

	it 'drags the nodes with the current simulation', ->
		# Collects the nodes that can be dragged with the given simulation
		getDraggableNodes = (simulation) ->
			nodes = []
			behavior = (selection) -> nodes.push(selection.datum())
			behavior.on = -> behavior
			simulation.drag = -> behavior
			d3.layout.force.and.returnValue(simulation)
			nodes

		first = new Place({id: 1, x: 20, y: 30})
		second = new Place({id: 2, x: 200, y: 30})
		activeTool.draggable = true

		nodes = getDraggableNodes(buildSimulation())
		mockNet.nodes.push(first)
		scope.$digest()
		expect(nodes).toContain first

		# Adding a node creates a new simulation
		nodes = getDraggableNodes(buildSimulation())
		mockNet.nodes.push(second)
		scope.$digest()
		expect(nodes).toContain first
		expect(nodes).toContain second

	it 'creates a state when clicking the canvas with the states tool', ->
		scope.net = new TransitionSystem({name: 'Spec TS'})
		scope.net.setActiveTool(new StateTool())
		event =
			target: svgElement
			clientX: 170
			clientY: 130

		scope.mouseDownOnCanvas(event)
		scope.mouseUpOnCanvas(event)
		scope.clickOnCanvas(event)

		expect([node.type, node.x, node.y] for node in scope.net.nodes).toEqual [['state', 70, 80]]

	it 'updates the simulation when moving the init state', ->
		ts = new TransitionSystem({name: 'Spec TS'})
		first = ts.addState(new Point({x: 20, y: 30}))
		second = ts.addState(new Point({x: 200, y: 30}))
		ts.setInitState(first)
		scope.net = ts
		scope.$digest()

		ts.setInitState(second)
		scope.$digest()
		expect(ts.simulation.nodes.calls.mostRecent().args[0]).toBe ts.nodes
		expect(ts.simulation.links.calls.mostRecent().args[0]).toBe ts.edges

	it 'deletes a self-loop without deleting the state or its other arrows', ->
		ts = new TransitionSystem({name: 'TS'})
		state = ts.addState({label: 'a', labelsToSelf: ['x']})
		ts.setInitState(state)
		ts.setActiveTool(new DeleteTool())
		scope.net = ts
		scope.$digest()

		svgElement.querySelector('.self-edge').dispatchEvent(new MouseEvent('click', {bubbles: true}))
		expect(state.labelsToSelf).toEqual []
		expect(ts.getInitState()).toBe state
		expect(svgElement.querySelector('.self-edge')).toBeNull()

	it 'starts a single simulation and stops it when leaving the editor', ->
		expect(d3.layout.force.calls.count()).toBe 1
		simulation = mockNet.simulation
		scope.$destroy()
		expect(simulation.stop).toHaveBeenCalled()
		expect(mockNet.simulation).toBeUndefined()

	it 'excludes empty edge text from fit and export bounds in Chromium', inject (svgExportService) ->
		pn = new PetriNet({name: 'PN'})
		p = pn.addNode(new Place({x: 400, y: 300}))
		t = pn.addNode(new Transition({x: 600, y: 300}))
		edge = pn.addEdge(new PnEdge({source: p, target: t, right: 1}))
		scope.net = pn
		scope.$digest()
		expect(svgElement.querySelector('.edge-label')).toBeNull()
		xml = svgExportService.serialize(pn.name, svgElement)
		doc = new DOMParser().parseFromString(xml, 'image/svg+xml')
		expect(doc.documentElement.viewBox.baseVal.width).toBeLessThan 300
		edge.right = 2
		scope.$digest()
		expect(svgElement.querySelector('.edge-label').textContent).toBe '2'

	it 'reserves the toolbar height above the canvas', ->
		layout = angular.element('<div class="editor-layout" style="height:500px"><div style="height:120px"></div></div>')
		angular.element(document.body).append(layout)
		layout.append(element)
		try
			expect(svgElement.clientHeight).toBe 380
		finally
			layout.remove()
