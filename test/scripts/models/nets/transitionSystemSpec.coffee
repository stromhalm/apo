describe 'TransitionSystem', ->
	ts = null
	first = null
	second = null

	beforeEach ->
		ts = new TransitionSystem({name: "foo"})
		first = ts.addNode(new State({label: "a"}))
		second = ts.addNode(new State({label: "b"}))
		ts.setInitState(first)

	it 'removes the hidden init node together with the init state', ->
		ts.deleteNode(first)
		expect(ts.nodes).toEqual [second]
		expect(ts.edges).toEqual []
		expect(ts.getInitState()).toBe false

	it 'keeps the init state when deleting another state', ->
		ts.deleteNode(second)
		expect(ts.getInitState()).toBe first

	it 'moves the init state to another state', ->
		ts.setInitState(second)
		expect(ts.getInitState()).toBe second
		expect((node for node in ts.nodes when node.type is "initState").length).toBe 1
