describe 'converterService', ->
	beforeEach module 'app'

	# Creates a transition system with arcs in both directions and a self loop
	createTransitionSystem = ->
		ts = new TransitionSystem({name: "foo"})
		a = ts.addNode(new State({label: "a", labelsToSelf: ["z"]}))
		b = ts.addNode(new State({label: "b"}))
		ts.addEdge(new TsEdge({source: a, target: b, right: 1, labelsRight: ["x", "y"], left: 1, labelsLeft: ["w"]}))
		ts.setInitState(a)
		ts

	it "should export the arcs of a transition system", inject ['converterService', (converterService) ->
		apt = converterService.getAptFromNet(createTransitionSystem())
		arcs = converterService.getAptBlockRows("arcs", apt)
		expect(arcs).toEqual ["a z a", "b w a", "a x b", "a y b"]
	]

	it "should preserve a transition system when exporting and importing it", inject ['converterService', (converterService) ->
		apt = converterService.getAptFromNet(createTransitionSystem())
		net = converterService.getNetFromApt(apt)
		expect(net.getInitState().getText()).toBe "a"
		expect(converterService.getAptBlockRows("arcs", converterService.getAptFromNet(net)).sort()).toEqual ["a x b", "a y b", "a z a", "b w a"]
	]

	it "should preserve dots in names and labels", inject ['converterService', (converterService) ->
		pn = new PetriNet({name: "v1.2"})
		place = pn.addNode(new Place({label: "p.1", tokens: 2}))
		transition = pn.addNode(new Transition({label: "t.type"}))
		pn.addEdge(new PnEdge({source: place, target: transition, right: 1}))

		net = converterService.getNetFromApt(converterService.getAptFromNet(pn))
		expect(net.name).toBe "v1.2"
		expect(node.label for node in net.nodes).toEqual ["p.1", "t.type"]
		expect(parseInt(net.nodes[0].tokens)).toBe 2
		expect(net.getEdgeWeight(net.nodes[0], net.nodes[1])).toBe 1
	]

	it "should import lists of places without weights", inject ['converterService', (converterService) ->
		net = converterService.getNetFromApt """
			.name "foo"
			.type PN
			.places
			a
			b
			c
			.transitions
			t
			.flows
			t: {a, b, c} -> {c,b, a}
			.initial_marking {a,b, 2*c}
		"""
		[a, b, c, t] = net.nodes
		expect(net.getPreset(t)).toEqual [a, b, c]
		expect(net.getPostset(t)).toEqual [a, b, c]
		expect(parseInt(place.tokens) for place in [a, b, c]).toEqual [1, 1, 2]
	]

	it "should only send names to the server that it accepts", inject ['converterService', (converterService) ->
		pn = new PetriNet({name: "foo"})
		place = pn.addNode(new Place({label: "Lager-Süd", tokens: 1}))
		transition = pn.addNode(new Transition({label: "1.t"}))
		pn.addEdge(new PnEdge({source: place, target: transition, right: 1}))

		apt = converterService.getServerAptFromNet(pn)
		expect(converterService.getAptBlockRows("places", apt)).toEqual ["Lager_x2d_S_xfc_d"]
		expect(converterService.getAptBlockRows("transitions", apt)).toEqual ["_x31__x2e_t"]
		expect(converterService.getAptBlockRows("flows", apt)).toEqual ["_x31__x2e_t: {1*Lager_x2d_S_xfc_d} -> {}"]

		net = converterService.getNetFromServerApt(apt)
		expect(node.label for node in net.nodes).toEqual ["Lager-Süd", "1.t"]
	]

	it "should restore the names of a transition system from the server", inject ['converterService', (converterService) ->
		ts = new TransitionSystem({name: "foo"})
		a = ts.addNode(new State({label: "s.0", labelsToSelf: ["z-1"]}))
		b = ts.addNode(new State({}))
		ts.addEdge(new TsEdge({source: a, target: b, right: 1, labelsRight: ["x.1"], left: 1, labelsLeft: ["y_1"]}))
		ts.setInitState(a)

		apt = converterService.getServerAptFromNet(ts)
		expect(converterService.getAptBlockRows("states", apt)).toEqual ["s_x2e_0[initial]", "1"]
		expect(converterService.getAptBlockRows("labels", apt)).toEqual ["y_1", "x_x2e_1", "z_x2d_1"]

		net = converterService.getNetFromServerApt(apt)
		expect(net.getInitState().label).toBe "s.0"
		expect(net.getInitState().labelsToSelf).toEqual ["z-1"]
		labels = []
		labels = labels.concat(edge.labelsLeft, edge.labelsRight) for edge in net.edges when edge.type is "tsEdge"
		expect(labels.sort()).toEqual ["x.1", "y_1"]
	]

	it 'distinguishes literal escape sequences from encoded names', inject (converterService) ->
		net = new PetriNet({name: 'PN'})
		names = ['p.1', 'p_x2e_1', '_x41_', 'x_x2e.', 'a_b']
		net.addNode(new Place({label: name})) for name in names
		apt = converterService.getServerAptFromNet(net)
		expect(new Set(converterService.getAptBlockRows('places', apt)).size).toBe names.length
		expect(node.label for node in converterService.getNetFromServerApt(apt).nodes).toEqual names

	it 'accepts tabs, multiple spaces and indented LTS rows', inject (converterService) ->
		ts = converterService.getNetFromApt('.name "X"\n.type LTS\n.states\na[initial]\n  b\n.labels\nx\n.arcs\n  a  x\tb  \n')
		edge = ts.edges[1]
		expect(edge.source).toBe ts.getInitState()
		expect(edge.target).toBe ts.getNodeByText('b')
		expect(edge.labelsRight).toEqual ['x']

	it 'rejects unknown references instead of creating broken edges', inject (converterService) ->
		pn = '.name "X"\n.type PN\n.places\np\n.transitions\nt\n.flows\nt: {p} -> {p}\n.initial_marking {p}\n'
		for invalid in ['t: {q}', 'u: {p}', 't: {t}']
			expect(converterService.getNetFromApt(pn.replace('t: {p}', invalid))).toBe false
		expect(converterService.getNetFromApt(pn.replace('-> {p}', '-> {2*q}'))).toBe false
		expect(converterService.getNetFromApt(pn.replace('marking {p}', 'marking {q}'))).toBe false
		expect(converterService.getNetFromApt(pn.replace('marking {p}', 'marking {}')).type).toBe 'pn'
		expect(converterService.getNetFromApt('.name "X"\n.type LTS\n.states\na\n.labels\nx\n.arcs\na x b\n')).toBe false

	it 'restores both endpoints by id even after deletions and reordering', inject (converterService) ->
		pn = new PetriNet({name: 'PN'})
		a = pn.addNode(new Place({tokens: 3}))
		b = pn.addNode(new Place({}))
		t = pn.addNode(new Transition({}))
		pn.deleteNode(b)
		pn.addEdge(new PnEdge({source: a, target: t, right: 2}))
		pn.nodes.reverse()
		restored = converterService.getNetFromData(angular.fromJson(angular.toJson(pn)))
		expect(restored.edges[0].source).toBe restored.nodes[1]
		expect(restored.edges[0].target).toBe restored.nodes[0]
		expect(restored.fireTransition(restored.nodes[0])).toBe true
		expect(restored.nodes[1].tokens).toBe 1

	it 'imports weighted flows by id with a separate display label and Windows line breaks', inject (converterService) ->
		code = [
			'.name "Test"', '.type PN', '.places', 'p', '.transitions', 't[label="go"]',
			'.flows', 't: {2*p} -> {3*p}', '.initial_marking {4*p}'
		].join('\r\n')
		pn = converterService.getNetFromApt(code)
		expect(pn.edges.length).toBe 1
		expect(pn.fireTransition(pn.getNodeByText('go'))).toBe true
		expect(pn.getNodeByText('p').tokens).toBe 5

	describe 'node positions', ->
		importNet = null
		exportNet = null
		beforeEach inject (converterService) ->
			importNet = (code, originalCode) -> converterService.getNetFromApt(code, originalCode)
			exportNet = (net, options) -> converterService.getAptFromNet(net, options)
			return

		petriNet = (place, transition = 't', name = 'p') ->
			".name \"PN\"\n.type PN\n.places\n#{place}\n.transitions\n#{transition}\n.flows\nt: {#{name}} -> {}\n.initial_marking {#{name}}\n"

		transitionSystem = (a, b = 'b') ->
			".name \"TS\"\n.type LTS\n.states\n#{a}\n#{b}\n.labels\nx\n.arcs\na x b\n"

		layout = (net) ->
			([node.getText(), node.x, node.y, node.fixed] for node in net.nodes when node.type isnt 'initState')

		it 'imports pinned and floating nodes of a petri net', ->
			expect(layout(importNet(petriNet('p[x="300", y="-50"]', 't[label="go", x="20", y="-8.5", floating]')))).toEqual [
				['p', 300, -50, true], ['go', 20, -8.5, false]
			]
			expect(layout(importNet(petriNet('p[floating="floating", x = "1", y = "2"]')))[0]).toEqual ['p', 1, 2, false]

		it 'lets nodes without a valid position float', ->
			for options in ['[x="1"]', '[x="1", y=""]', '[x="1", y="2a"]']
				expect(layout(importNet(petriNet("p#{options}", "t#{options}")))).toEqual [['p', 0, 0, false], ['t', 0, 0, false]]

		it 'keeps spaces and brackets in place names', ->
			for name in ['p 1', 'p[a]', 'p[1]', 'p[n=1]', 'p[x=1]', 'p[a="b"]']
				expect(layout(importNet(petriNet(name, 't', name)))[0]).toEqual [name, 0, 0, false]
				expect(layout(importNet(petriNet("#{name}[x=\"1\", y=\"2\"]", 't', name)))[0]).toEqual [name, 1, 2, true]

		it 'imports the positions and the initial state of a transition system', ->
			for options in ['[initial, x="100", y="20"]', '[x="100", y="20", initial="true"]', ' [initial, x="100", y="20"]']
				ts = importNet(transitionSystem("a#{options}", 'b[x="5", y="6", floating]'))
				expect(layout(ts)).toEqual [['a', 100, 20, true], ['b', 5, 6, false]]
				expect(ts.getInitState().getText()).toBe 'a'
				[initNode] = (node for node in ts.nodes when node.type is 'initState')
				expect([initNode.x, initNode.y]).toEqual [40, 20]

		it 'takes the positions of a transition system from the original code if given', ->
			normalized = transitionSystem('a[initial]')
			original = transitionSystem('a[initial, x="100", y="20"]', 'b[x="5", y="6", floating]')
			expect(layout(importNet(normalized, original))).toEqual [['a', 100, 20, true], ['b', 5, 6, false]]
			original = '/* .states */\n' + transitionSystem('a[initial, x="100", y=20] // a[x="1", y="1"]\nb /* b */ [x=5, y=-6]', '')
			expect(layout(importNet(normalized, original))).toEqual [['a', 100, 20, true], ['b', 5, -6, true]]
			original = transitionSystem('a[initial, x="100", y="20"] b[x="5", y="6"]', '')
			expect(layout(importNet(normalized, original))).toEqual [['a', 100, 20, true], ['b', 5, 6, true]]
			original = '.name "TS".description "the .states a[x=1, y=1]".type LTS.states a[initial, x=100, y=20] b[x=5, y=6]'
			expect(layout(importNet(normalized, original))).toEqual [['a', 100, 20, true], ['b', 5, 6, true]]
			expect(layout(importNet(normalized, 'unreadable'))).toEqual [['a', 0, 0, false], ['b', 0, 0, false]]

		it 'exports positions only on request', ->
			pn = importNet(petriNet('p[x="300.4", y="-50"]', 't[x="1", y="2", floating]'))
			expect(exportNet(pn)).toBe exportNet(importNet(petriNet('p')))
			expect(exportNet(pn, {withPositions: true})).toContain 'p[x="300", y="-50"]\n'
			expect(exportNet(pn, {withPositions: true})).toContain 't[x="1", y="2", floating]\n'

		it 'never sends positions to the APT server', inject (converterService) ->
			pn = importNet(petriNet('p[x="300", y="-50"]'))
			expect(converterService.getServerAptFromNet(pn)).not.toContain 'x='

		it 'preserves the layout when exporting and importing', ->
			for net in [
				importNet(petriNet('p 1[x="300", y="-50"]', 't[x="1", y="2", floating]', 'p 1'))
				importNet(transitionSystem('a[initial, x="100", y="20"]', 'b[x="5", y="6", floating]'))
			]
				copy = importNet(exportNet(net, {withPositions: true}))
				expect(layout(copy)).toEqual layout(net)
				expect(copy.getInitState?()?.getText()).toBe net.getInitState?()?.getText()
