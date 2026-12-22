import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "output", "previewK", "previewRating", "previewStatus"]
  static values = { previewUrl: String, loadingMessage: String, errorMessage: String }

  update() {
    this.outputTarget.value = this.inputTarget.value
    if (this.hasPreviewKTarget) this.previewKTarget.textContent = this.inputTarget.value
    if (!this.hasPreviewUrlValue || this.previewRatingTargets.length === 0) return

    clearTimeout(this.previewTimer)
    this.previewRequest?.abort()
    this.previewRequest = null
    this.previewStatusTarget.textContent = this.loadingMessageValue
    const kFactor = this.inputTarget.value
    this.previewTimer = setTimeout(() => this.refreshPreview(kFactor), 120)
  }

  disconnect() {
    clearTimeout(this.previewTimer)
    this.previewRequest?.abort()
    this.previewRequest = null
  }

  async refreshPreview(kFactor) {
    const request = new AbortController()
    this.previewRequest = request
    let succeeded = false

    try {
      const url = new URL(this.previewUrlValue, window.location.href)
      url.searchParams.set("k_factor", kFactor)
      const response = await fetch(url, { headers: { Accept: "application/json" }, signal: request.signal })
      const ratings = await response.json()
      if (!response.ok) throw new Error("Preview request failed")

      this.previewRatingTargets.forEach((target) => {
        const rating = ratings[target.dataset.playerId]
        if (rating == null) throw new Error("Missing preview rating")
        target.textContent = String(rating)
      })
      succeeded = true
    } catch (error) {
      if (error.name === "AbortError") return
    } finally {
      if (this.previewRequest === request) {
        this.previewStatusTarget.textContent = succeeded ? "" : this.errorMessageValue
        this.previewRequest = null
      }
    }
  }
}
