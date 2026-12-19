import { ComponentFixture, TestBed } from '@angular/core/testing';

import { SampleLib } from './sample-lib';

describe('SampleLib', () => {
  let component: SampleLib;
  let fixture: ComponentFixture<SampleLib>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [SampleLib],
    }).compileComponents();

    fixture = TestBed.createComponent(SampleLib);
    component = fixture.componentInstance;
    await fixture.whenStable();
  });

  it('should create', () => {
    expect(component).toBeTruthy();
  });
});
