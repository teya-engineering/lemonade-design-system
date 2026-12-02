/// <reference types="vite/client" />
import { describe, expect, it } from 'vitest'
import { iconNames, flagNames, brandLogoNames } from '../src/index'

const sourceNames = (files: Record<string, unknown>) =>
  Object.keys(files).map((path) => path.slice(path.lastIndexOf('/') + 1, -'.svg'.length)).sort()

describe('asset manifests', () => {
  it('lists every asset in svg/', () => {
    expect([...iconNames].sort()).toEqual(sourceNames(import.meta.glob('../../svg/icons/*.svg')))
    expect([...flagNames].sort()).toEqual(sourceNames(import.meta.glob('../../svg/flags/*.svg')))
    expect([...brandLogoNames].sort()).toEqual(sourceNames(import.meta.glob('../../svg/brandLogos/*.svg')))
  })

  it('uses kebab-case icon names', () => {
    expect(iconNames).toContain('arrow-corner-down-left')
  })
})
