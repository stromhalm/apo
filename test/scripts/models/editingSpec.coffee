describe 'editing arrows', ->
	beforeEach module 'app'

	it 'preserves existing weights when drawing in either direction', ->
		net = new PetriNet({name: 'PN'})
		p = net.addNode(new Place({tokens: 1}))
		t = net.addNode(new Transition({}))
		edge = net.addEdge(new PnEdge({source: p, target: t, right: 3}))
		line = d3.select(document.createElement('div'))
		arrows = new ArrowTool()
		arrows.mouseUpOnNode(net, t, p, line)
		expect(net.isFirable(t)).toBe false
		arrows.mouseUpOnNode(net, p, t, line)
		expect(edge.left).toBe 1
		edge.left = 4
		arrows.mouseUpOnNode(net, p, t, line)
		expect([edge.right, edge.left]).toEqual [3, 4]
		expect(net.edges.length).toBe 1

	it 'discards chip edits on cancel for loops and both arrow directions', inject (converterService) ->
		ts = new TransitionSystem({name: 'TS'})
		a = ts.addState({label: 'a', labelsToSelf: ['loop']})
		b = ts.addState({label: 'b'})
		edge = ts.addEdge(new TsEdge({source: a, target: b, left: 1, right: 1, labelsLeft: ['l'], labelsRight: ['r']}))
		dialog =
			runDialog: (options) ->
				input.value.pop() for input in options.formElements when input.type is 'textArray'
				{then: (done) -> done(null)}
		tool = new LabelTsTool()
		tool.mouseDownOnNode(ts, a, null, dialog, angular.noop, converterService)
		tool.mouseDownOnEdge(ts, edge, dialog, angular.noop, converterService)
		expect(a.labelsToSelf).toEqual ['loop']
		expect(edge.labelsLeft).toEqual ['l']
		expect(edge.labelsRight).toEqual ['r']

	it 'removes the hidden node when deleting only the initial arrow', ->
		ts = new TransitionSystem({name: 'TS'})
		a = ts.addState({label: 'a'})
		ts.setInitState(a)
		new DeleteTool().mouseDownOnEdge(ts, ts.edges[0])
		expect(ts.nodes).toEqual [a]
		expect(ts.edges).toEqual []
		expect(ts.getInitState()).toBe false
