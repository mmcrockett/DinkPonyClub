import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "output", "dynamic", "previewK", "previewDynamic", "previewRating", "previewStatus"]
  static values = { previewUrl: String, dynamicLabel: String, loadingMessage: String, errorMessage: String, reloadMessage: String }

  update() {
    this.outputTarget.value = this.inputTarget.value
    if (!this.hasPreviewUrlValue || this.previewRatingTargets.length === 0) return

    clearTimeout(this.previewTimer)
    this.previewRequest?.abort()
    this.previewRequest = null
    this.previewStatusTarget.textContent = this.loadingMessageValue
    const kFactor = this.inputTarget.value
    const dynamic = this.dynamicTarget.checked
    this.previewTimer = setTimeout(() => this.refreshPreview(kFactor, dynamic), 120)
  }

  disconnect() {
    clearTimeout(this.previewTimer)
    this.previewRequest?.abort()
    this.previewRequest = null
  }

  async refreshPreview(kFactor, dynamic) {
    const request = new AbortController()
    this.previewRequest = request
    let message = this.errorMessageValue

    try {
      const url = new URL(this.previewUrlValue, window.location.href)
      url.searchParams.set("k_factor", kFactor)
      url.searchParams.set("dynamic", dynamic ? "1" : "0")
      this.previewRatingTargets.forEach((target) => url.searchParams.append("player_ids[]", target.dataset.playerId))
      const response = await fetch(url, { headers: { Accept: "application/json" }, signal: request.signal })
      const ratings = await response.json()
      if (ratings.error === "preview_unavailable") message = this.reloadMessageValue
      if (!response.ok) throw new Error("Preview request failed")

      const values = this.previewRatingTargets.map((target) => ratings[target.dataset.playerId])
      if (values.some((rating) => !Number.isFinite(rating))) throw new Error("Missing preview rating")

      this.previewRatingTargets.forEach((target, index) => { target.textContent = String(values[index]) })
      this.previewKTarget.textContent = kFactor
      this.previewDynamicTarget.textContent = dynamic ? `, ${this.dynamicLabelValue}` : ""
      message = ""
    } catch (error) {
      if (error.name === "AbortError") return
    } finally {
      if (this.previewRequest === request) {
        this.previewStatusTarget.textContent = message
        this.previewRequest = null
      }
    }
  }
}
