###
	This tool is active in all nets.
	It is used to draw directed edges between nodes.
###

class @ArrowTool extends @Tool
	constructor: ->
		super()
		@name = "Arrows"
		@icon = "keyboard_backspace"
		@description = "Connect nodes in the graph via arrows"

	mouseDownOnNode: (net, node, dragLine) ->
		dragLine.style('marker-start', '').style('marker-end', 'url(#endArrow)').classed('hidden', false).attr('d', 'M' + node.x + ',' + node.y + 'L' + node.x + ',' + node.y)

	mouseUpOnNode: (net, mouseUpNode, mouseDownNode, dragLine) ->
		markEdgeChanged = (edge) ->
			edge.renderVersion = (edge.renderVersion ? 0) + 1
			edge
		return if not mouseDownNode
		dragLine.attr('d', null).classed('hidden', true).style('marker-start', '').style('marker-end', '') # needed by FF

		# check for drag-to-self
		if mouseUpNode == mouseDownNode
			return

		for edge in net.edges when edge.source is mouseDownNode and edge.target is mouseUpNode
			existingLeftEdge = edge
		if existingLeftEdge
			return if existingLeftEdge.right >= 1
			existingLeftEdge.right = 1
			markEdgeChanged(existingLeftEdge)
		else
			for edge in net.edges when edge.source is mouseUpNode and edge.target is mouseDownNode
				existingRightEdge = edge
			if existingRightEdge
				return if existingRightEdge.left >= 1
				existingRightEdge.left = 1
				markEdgeChanged(existingRightEdge)
		
		# Create new edge
		if not existingLeftEdge and not existingRightEdge
			if net.isConnectable(mouseDownNode, mouseUpNode)
				if net.type is "pn"
					edge = new PnEdge({source: mouseDownNode, target: mouseUpNode, right: 1})
				else
					edge = new TsEdge({source: mouseDownNode, target: mouseUpNode, right: 1})
				net.addEdge(edge)
