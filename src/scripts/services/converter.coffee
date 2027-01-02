# Convert between editor models, local storage data and APT text.
class Converter extends Service
	constructor: ->

		# Restore any net object from serialized data
		@getNetFromData = (netData) ->

			if netData.type is "lts"
				net = new TransitionSystem(netData)
			else
				net = new PetriNet(netData)
				net.nodes = (@getNodeFromData(node) for node in net.nodes)
				net.edges = (@getEdgeFromData(edge) for edge in net.edges)

			# Stored edges contain copies of their endpoints. Reconnect them in one pass.
			nodes = new Map()
			nodes.set(node.id, node) for node in net.nodes
			for edge in net.edges
				edge.source = nodes.get(edge.source.id)
				edge.target = nodes.get(edge.target.id)
			net

		@getNodeFromData = (nodeData) ->
			switch nodeData.type
				when "transition" then return new Transition(nodeData)
				when "place" then return new Place(nodeData)
				when "state" then return new State(nodeData)
				when "initState" then return new InitState(nodeData)
				else return new Node(nodeData)

		@getEdgeFromData = (edgeData) ->
			switch edgeData.type
				when "pnEdge" then return new PnEdge(edgeData)
				when "tsEdge" then return new TsEdge(edgeData)
				when "tsInitEdge" then return new TsInitEdge(edgeData)
				else return new Edge(edgeData)

		# The APT server only accepts names made of letters, digits and underscores that don't start with a digit.
		# Numbers are fine as well. All other characters are replaced by their char code, e.g. "p.1" by "p_x2e_1".
		encodeName = (name) ->
			name = String(name)
			return name if /^\d+$/.test(name)
			# Escape the prefix itself, including partial sequences next to an encoded character.
			name.replace(/^\d|_(?=x)|[^A-Za-z0-9_]/g, (char) -> "_x#{char.charCodeAt(0).toString(16)}_")

		@decodeName = (name) ->
			String(name).replace(/_x([0-9a-f]+)_/g, (match, code) -> String.fromCharCode(parseInt(code, 16)))

		# Get APT code with names that are accepted by the APT server
		@getServerAptFromNet = (net) -> @getAptFromNet(net, {formatName: encodeName})

		# Create a net from the APT server's response
		@getNetFromServerApt = (aptCode) ->
			net = @getNetFromApt(aptCode)
			return net if not net
			node.label = @decodeName(node.label) for node in net.nodes
			for node in net.nodes when node.labelsToSelf
				node.labelsToSelf = (@decodeName(label) for label in node.labelsToSelf)
			for edge in net.edges when edge.type is "tsEdge"
				edge.labelsLeft = (@decodeName(label) for label in edge.labelsLeft)
				edge.labelsRight = (@decodeName(label) for label in edge.labelsRight)
			net

		@getAptFromNet = (net, {formatName, withPositions} = {}) ->
			formatName ?= (name) -> name
			getName = (node) -> formatName(node.getText())

			# Nodes with their options, e.g. `a[initial, x="10", y="-20", floating]`.
			# Positions are quoted because the APT server rejects negative numbers otherwise.
			getNodeRow = (node, options = []) ->
				if withPositions
					options.push "x=\"#{Math.round(node.x)}\"", "y=\"#{Math.round(node.y)}\""
					options.push "floating" unless node.fixed
				getName(node) + if options.length then "[#{options.join(", ")}]" else ""

			code = ""
			rows = []
			rows.push ".name \"#{net.name}\""

			# convert transition systems
			if net.type is "lts"
				rows.push ".type LTS"
				rows.push ""

				# add states
				rows.push ".states"
				initState = net.getInitState()
				for state in net.nodes when state.type is "state"
					rows.push getNodeRow(state, if state is initState then ["initial"] else [])
				rows.push ""

				# add labels
				rows.push ".labels"
				labels = []
				for edge in net.edges
					if edge.type is "tsEdge"
						labels.push label for label in edge.labelsLeft when labels.indexOf(label) is -1 if edge.left >= 1
						labels.push label for label in edge.labelsRight when labels.indexOf(label) is -1 if edge.right >= 1
				for node in net.nodes
					if node.type is "state"
						labels.push label for label in node.labelsToSelf when labels.indexOf(label) is -1

				rows.push formatName(label) for label in labels
				rows.push ""

				# add arcs
				rows.push ".arcs"
				for state in net.nodes when state.type is "state"
					for labelToSelf in state.labelsToSelf
						rows.push getName(state) + " " + formatName(labelToSelf) + " " + getName(state)
				for edge in net.edges
					if edge.type is "tsEdge"
						if edge.left >= 1 and edge.labelsLeft.length isnt 0
							rows.push "" + getName(edge.target) + " " + formatName(label) + " " + getName(edge.source) for label in edge.labelsLeft
						if edge.right >= 1 and edge.labelsRight.length isnt 0
							rows.push "" + getName(edge.source) + " " + formatName(label) + " " + getName(edge.target) for label in edge.labelsRight

			# convert petri nets
			else if net.type is "pn"
				rows.push ".type PN"
				rows.push ""

				# add places
				rows.push ".places"
				for place in net.nodes when place.type is "place"
					rows.push getNodeRow(place)
				rows.push ""

				# add transitions
				rows.push ".transitions"
				for transition in net.nodes when transition.type is "transition"
					rows.push getNodeRow(transition)
				rows.push ""

				# add flows
				rows.push ".flows"
				for transition in net.nodes when transition.type is "transition"
					row = getName(transition) + ": {"
					preset = net.getPreset(transition)
					for place, index in preset
						row += net.getEdgeWeight(place, transition) + "*" + getName(place)
						row += ", " if index isnt preset.length - 1
					row += "} -> {"
					postset = net.getPostset(transition)
					for place, index in postset
						row += net.getEdgeWeight(transition, place) + "*" + getName(place)
						row += ", " if index isnt postset.length - 1
					row += "}"
					rows.push row
				rows.push ""

				# add initial marking
				row = ".initial_marking {"
				placesWithTokens = []
				placesWithTokens.push place for place in net.nodes when place.type is "place" and place.tokens >= 1
				for place, index in placesWithTokens
					row += place.tokens + "*" + getName(place)
					row += ", " if index isnt placesWithTokens.length - 1
				row += "}"
				rows.push row

			# return code as String
			code += row + "\n" for row in rows
			return code

		# The original code is only needed for normalized code, which lacks the positions of transition systems
		@getNetFromApt = (aptCode, originalCode = "") ->
			try
				name = @getAptBlock("name", aptCode).split('"')[1]
				switch @getAptBlock("type", aptCode).trim().split(/\s+/)[0]
					when "LTS" then readTransitionSystem(name, aptCode, originalCode)
					when "PN", "LPN" then readPetriNet(name, aptCode)
					else false
			catch error
				false

		# Split a row like `p[x="10", y="-20", floating]` into its name and options. Names like `p[n=1]` are possible,
		# so brackets only hold options if there is a quoted position.
		readRow = (row) ->
			[match, name, list] = row.match(/^(.*?)\s*\[((?:"[^"]*"|[^"\]])*\bx\s*=\s*"[^"]*"(?:"[^"]*"|[^"\]])*)\]$/) ? [row, row, ""]
			{name, options: readOptions(list)}

		readOptions = (list) ->
			options = {}
			for option in list.match(/(?:"[^"]*"|[^",])+/g) ? []
				[key, value = "true"] = option.split("=")
				options[key.trim()] = value.trim().replace(/^"(.*)"$/, "$1")
			options

		# Nodes stay at their position unless they are marked as floating
		setPosition = (node, {x, y, floating = "false"}) ->
			return false unless x and y and isFinite(x) and isFinite(y)
			node.x = node.px = Number(x)
			node.y = node.py = Number(y)
			node.fixed = floating is "false"
			true

		# Opposite directions share a single editor edge.
		findEdge = (net, source, target) ->
			for edge in net.edges
				return edge if edge.source is source and edge.target is target
				return edge if edge.source is target and edge.target is source

		addArc = (net, source, label, target) ->
			return source.labelsToSelf.push(label) if source is target
			edge = findEdge(net, source, target) or net.addEdge(new TsEdge({source, target}))
			if edge.source is source
				edge.right = 1
				edge.labelsRight.push(label)
			else
				edge.left = 1
				edge.labelsLeft.push(label)

		setStatePosition = (net, state, options) ->
			return unless state and setPosition(state, options)
			# Place the hidden node of the initial arrow next to its state
			for edge in net.edges when edge.type is "tsInitEdge" and edge.target is state
				edge.source.x = edge.source.px = state.x - edge.length
				edge.source.y = edge.source.py = state.y
			return

		# Code for the APT server has simple names, but can contain comments and several states per line
		readOriginalPositions = (net, states, code) ->
			code = code.replace(/("[^"]*")|\/\/.*|\/\*[^]*?\*\//g, (match, text) -> text ? " ")
			# Skip quoted texts like the description
			pattern = /"[^"]*"|(\w+)\s*\[((?:"[^"]*"|[^"\]])*)\]/g
			while match = pattern.exec(code)
				setStatePosition(net, states.get(match[1]), readOptions(match[2])) if match[1]
			return

		readTransitionSystem = (name, code, originalCode) =>
			net = new TransitionSystem({name})
			states = new Map()
			for row in @getAptBlockRows("states", code)
				{name: stateName, options} = readRow(row)
				label = stateName.split(/\s+/)[0].replace(/\[initial(?:="true")?\]/, "")
				state = net.addState({label})
				states.set(label, state)
				net.setInitState(state) if options.initial is "true" or /\[initial(?:="true")?\]/.test(row)
				setStatePosition(net, state, options)
			readOriginalPositions(net, states, originalCode)

			for row in @getAptBlockRows("arcs", code)
				[from, label, to] = row.split(/\s+/)
				return false unless states.has(from) and states.has(to)
				addArc(net, states.get(from), label, states.get(to))
			net

		# Flow lists and markings both contain entries of the form "p" or "2*p".
		readPlaces = (list, places, visit) ->
			return if not list.trim()
			for entry in list.split(",")
				[match, count, id] = entry.trim().match(/^(?:(\d+)\s*\*\s*)?([^*]+)$/)
				throw new Error("Unknown place #{id}") unless places.has(id)
				visit(places.get(id), Number(count ? 1))

		addFlow = (net, source, target, weight) ->
			edge = findEdge(net, source, target) or net.addEdge(new PnEdge({source, target}))
			if edge.source is source then edge.right = weight else edge.left = weight

		readPetriNet = (name, code) =>
			net = new PetriNet({name})
			places = new Map()
			transitions = new Map()
			for row in @getAptBlockRows("places", code)
				{name: label, options} = readRow(row)
				place = net.addNode(new Place({label}))
				setPosition(place, options)
				places.set(label, place)

			# Flows refer to transition IDs regardless of the displayed label.
			for row in @getAptBlockRows("transitions", code)
				id = row.split(/[\s\[]/)[0]
				label = row.match(/label="([^"]*)"/)?[1] ? id
				transition = net.addNode(new Transition({label}))
				setPosition(transition, readRow(row).options)
				transitions.set(id, transition)

			for row in @getAptBlockRows("flows", code)
				[match, id, preset, postset] = row.match(/^(.+?):\s*\{([^}]*)\}\s*->\s*\{([^}]*)\}/)
				transition = transitions.get(id.trim())
				return false unless transition
				readPlaces preset, places, (place, weight) -> addFlow(net, place, transition, weight)
				readPlaces postset, places, (place, weight) -> addFlow(net, transition, place, weight)

			marking = @getAptBlock("initial_marking", code).match(/\{([^}]*)\}/)[1]
			readPlaces marking, places, (place, count) -> place.tokens = count
			net

		# Keywords that start a new block. Other dots can be part of names and labels.
		aptKeywords = "name|description|type|places|transitions|flows|initial_marking|final_markings|states|labels|arcs"
		nextAptBlock = new RegExp("(?:^|\\s)\\.(?:#{aptKeywords})\\b")

		# get the text between the specified block and the next block
		@getAptBlock = (blockName, aptCode) ->
			aptCode.split(new RegExp("(?:^|\\s)\\.#{blockName}\\b"))[1].split(nextAptBlock)[0]

		@getAptBlockRows = (blockName, aptCode) ->
			rows = @getAptBlock(blockName, aptCode).split(/\r?\n/)
			(row.trim() for row in rows when row.trim())
