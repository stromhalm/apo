class @TransitionSystem extends @Net
	constructor: (netObject) ->
		super(netObject)
		@type = "lts"

		@nodes = (
			for node in @nodes
				if node.type == 'initState' then new InitState(node) else new State(node)
		)

		@edges = (
			for edge in @edges
				if edge.type == 'tsInitEdge' then new TsInitEdge(edge) else new TsEdge(edge)
		)

		# Setup for the transition systems tools in the right order
		@tools = [
			new MoveTool()
			new StateTool()
			new ArrowTool()
			new DeleteTool()
			new InitStateTool()
			new LabelTsTool()
		]

		# Setup for the transition systems analyzers in the right order
		@analyzers = [
			new ExamineLts()
			new Synthesizer()
		]

	# Add a state to the net
	addState: (point) ->
		state = new State(point)
		@addNode(state)

	# Deleting the init state also deletes the hidden node that marks it
	deleteNode: (deleteNode) ->
		isInitState = deleteNode is @getInitState()
		super(deleteNode)
		if isInitState
			super(node) for node in @nodes when node.type is "initState"

	deleteEdge: (edge) ->
		if edge.type is "tsInitEdge" then @deleteNode(edge.source) else super(edge)

	# Every drawn direction needs at least one label to be representable in APT.
	aptError: ->
		for edge in @edges when edge.type is "tsEdge"
			if edge.right and not edge.labelsRight.length
				return "Add a label to #{edge.source.getText()} → #{edge.target.getText()} first."
			if edge.left and not edge.labelsLeft.length
				return "Add a label to #{edge.target.getText()} → #{edge.source.getText()} first."
		false

	# Get the nets init state
	getInitState: ->
		for node in @nodes when node.type is "initState"
			initNode = node
		return @getPostset(initNode)[0] if initNode
		return false

	# Set the nets init state. Internally the editor uses a hidden node.
	setInitState: (state) ->
		@deleteNode(node) for node in @nodes when node.type is "initState"
		initState = new InitState()
		@addNode(initState)
		arrow = new TsInitEdge({source: initState, target: state, right: 1})
		@addEdge(arrow)
