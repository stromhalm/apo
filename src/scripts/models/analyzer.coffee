###
	This is an abstract class for nets analyzers.
###

class @Analyzer
	constructor: () ->
		@name = ""
		@icon = "help_outline"
		@description = ""
		@ok = "generate"
		@cancel = "close"
		@offlineCapable = false

	run: (apt, netStorageService, converterService, currentNet, formDialogService, event, internetConnection) ->
		formElements = @inputOptions(currentNet, netStorageService)
		outputElements = []
		@staticError = (net) => net.aptError?() or @initialError(net)
		if not @offlineCapable and not internetConnection
			@staticError = -> "Couldn't connect to server!"

		formDialogService.runDialog
			title: @name
			text: @description
			ok: @ok
			cancel: @cancel
			event: event
			staticError: @staticError
			net: currentNet
			formElements: formElements
			outputElements: outputElements
			onComplete: (inputOptions) =>
				@analyze(inputOptions, outputElements, currentNet, apt, converterService, netStorageService, formDialogService)

	initialError: (currentNet) -> false
	inputOptions: (currentNet, netStorageService) ->
	analyze: (inputOptions, apt, currentNet, converterService, netStorageService) ->

	# Wait for the APT server's response. Errors are shown in the dialog.
	handleResponse: (request, outputElements, formDialogService, onSuccess) ->
		showError = (message) ->
			outputElements.splice(0)
			outputElements.push({
				name: "Error"
				value: message
				type: "text"
				flex: 100
				touched: true
				validation: -> "" # show as invalid
			})
			formDialogService.scrollToBottom()

		request.then(
			(response) -> if response.data.error then showError(response.data.error) else onSuccess(response.data)
			-> showError("Couldn't connect to server!")
		)
