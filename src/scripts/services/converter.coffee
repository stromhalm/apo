###
	The converter service is used to convert between the APT file format <-> native models.
	Also because $localStrorage uses json Strings for browser storage, class types can't be preserved.
	Therefore (to access class methods) this scervice can recreate classes from its data.
###

class Converter extends Service
	constructor: ->

		# Restore any net object from serialized data
		@getNetFromData = (netData) ->

			net = new TransitionSystem(netData) if netData.type == "lts"
			net = new PetriNet(netData) if netData.type == "pn"

			net.nodes = (@getNodeFromData(node) for node in net.nodes)
			net.edges = (@getEdgeFromData(edge) for edge in net.edges)

			# Restore edge's node pointers
			for edge in net.edges
				(edge.source = node) for node in net.nodes when node.id == edge.source.id
				(edge.target = node) for node in net.nodes when node.id == edge.target.id
			
			return net
		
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
		@getServerAptFromNet = (net) -> @getAptFromNet(net, encodeName)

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

		@getAptFromNet = (net, formatName = (name) -> name) ->
			getName = (node) -> formatName(node.getText())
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
					if state is initState
						initial = "[initial]"
					else
						initial = ""
					rows.push getName(state) + initial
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
					rows.push getName(place)
				rows.push ""

				# add transitions
				rows.push ".transitions"
				for transition in net.nodes when transition.type is "transition"
					rows.push getName(transition)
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

		@getNetFromApt = (aptCode) ->
			try
				name = @getAptBlock("name", aptCode).split("\"")[1]
				if @isPartOfString("LTS", @getAptBlock("type", aptCode))
					net = new TransitionSystem({name: name})

					# add states
					states = @getAptBlockRows("states", aptCode)
					for stateLabel in states
						stateLabel = stateLabel.split(" ")[0]
						if @isPartOfString("[initial]", stateLabel) or @isPartOfString("[initial=\"true\"]", stateLabel)
							initial = true
							stateLabel = stateLabel.replace("[initial]", "").replace("[initial=\"true\"]", "")
						else
							initial = false
						state = new State({label: stateLabel})
						net.addState(state)
						net.setInitState(net.getNodeByText(stateLabel)) if initial

					# add edges
					edges = @getAptBlockRows("arcs", aptCode)
					for edgeCode in edges
						[from, label, to] = edgeCode.split(/\s+/)
						source = net.getNodeByText(from)
						target = net.getNodeByText(to)
						return false unless source and target
						existingEdge = false

						if source is target
							source.labelsToSelf.push label
						else
							for edge in net.edges when edge.source is source and edge.target is target
								existingEdge = edge
							if existingEdge
								existingEdge.right = 1
								existingEdge.labelsRight.push label
							else
								for edge in net.edges when edge.source is target and edge.target is source
									existingEdge = edge
								if existingEdge
									existingEdge.left = 1
									existingEdge.labelsLeft.push label
								else
									edge = new TsEdge
										source: source
										right: 1
										labelsRight: [label]
										target: target
									net.addEdge(edge)

				else if @isPartOfString("PN", @getAptBlock("type", aptCode))
					net = new PetriNet({name: name})

					# add places
					places = @getAptBlockRows("places", aptCode)
					for placeLabel in places
						place = new Place({label: placeLabel})
						net.addNode(place)

					# add transitions
					transitionLabels = new Map()
					transitions = @getAptBlockRows("transitions", aptCode)
					for transitionRow in transitions
						transitionId = transitionRow.split(" ")[0].split("[")[0]

						# labels are saved and applied later
						if @isPartOfString("label=", transitionRow)
							transitionLabels.set(transitionId, transitionRow.split("label=\"")[1].split("\"")[0])
						transition = new Transition({label: transitionId})
						net.addNode(transition)

					# add edges
					flows = @getAptBlockRows("flows", aptCode)
					for flow in flows
						transition = net.getNodeByText(flow.split(": {")[0])
						return false unless transition.type is "transition"
						preset = @getAptList(flow.split(": {")[1].split("}")[0])
						postset = @getAptList(flow.split("-> {")[1].split("}")[0])

						# only create edges if they not already exist
						for edge in preset
							if edge isnt ""
								existingEdge = false
								if @isPartOfString("*", edge)
									weight = edge.split("*")[0]
									place = net.getNodeByText(edge.split("*")[1])
								else
									weight = 1
									place = net.getNodeByText(edge)
								return false unless place.type is "place"
								for edge in net.edges when edge.source is place and edge.target is transition
									existingEdge = edge
								if existingEdge
									existingEdge.right = weight
								else
									for edge in net.edges when edge.source is transition and edge.target is place
										existingEdge = edge
								if existingEdge
									existingEdge.left = weight
								else
									edge = new PnEdge({source: place, target: transition, right: weight})
									net.addEdge(edge)

						for edge in postset
							if edge isnt ""
								existingEdge = false
								if @isPartOfString("*", edge)
									weight = edge.split("*")[0]
									place = net.getNodeByText(edge.split("*")[1])
								else
									weight = 1
									place = net.getNodeByText(edge)
								return false unless place.type is "place"
								for edge in net.edges when edge.source is transition and edge.target is place
									existingEdge = edge
								if existingEdge
									existingEdge.right = weight
								else
									for edge in net.edges when edge.source is place and edge.target is transition
										existingEdge = edge
								if existingEdge
									existingEdge.left = weight
								else
									edge = new PnEdge({source: transition, target: place, right: weight})
									net.addEdge(edge)

					# add initial tokens
					markings = @getAptList(@getAptBlock("initial_marking", aptCode).split("{")[1].split("}")[0])
					for marking in markings when marking isnt ""
						if @isPartOfString("*", marking)
							number = marking.split("*")[0]
							place = net.getNodeByText(marking.split("*")[1])
						else
							number = 1
							place = net.getNodeByText(marking)
						return false unless place.type is "place"
						place.tokens = number

					# rename transitions from id's to labels
					transitionLabels.forEach (label, transitionId) ->
						net.getNodeByText(transitionId).label = label

			catch error
				console.error error
				return false
			return net

		# checks if the searchFor string is part of the searchIn string
		@isPartOfString = (searchFor, searchIn) ->
			searchIn.replace(searchFor, "") isnt searchIn

		# Keywords that start a new block. Other dots can be part of names and labels.
		aptKeywords = "name|description|type|places|transitions|flows|initial_marking|final_markings|states|labels|arcs"
		nextAptBlock = new RegExp("(?:^|\\s)\\.(?:#{aptKeywords})\\b")

		# get the text between the specified block and the next block
		@getAptBlock = (blockName, aptCode) ->
			aptCode.split(new RegExp("(?:^|\\s)\\.#{blockName}\\b"))[1].split(nextAptBlock)[0]

		# get the entries of a comma separated list
		@getAptList = (list) -> (entry.trim() for entry in list.split(","))

		@getAptBlockRows = (blockName, aptCode) ->
			if @isPartOfString("\r\n", aptCode)
				block = @getAptBlock(blockName, aptCode).split("\r\n") # use Windows linebreaks
			else
				block = @getAptBlock(blockName, aptCode).split("\n") # use Unix linebreaks
			rows = []
			rows.push row.trim() for row in block when row.trim() isnt ""
			return rows
