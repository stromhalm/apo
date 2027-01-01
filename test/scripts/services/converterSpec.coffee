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
